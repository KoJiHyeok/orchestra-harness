#!/usr/bin/env bash
# 세션 밖에서 루프를 한 바퀴 돌린다. cron 이나 launchd 가 주기적으로 부른다.
#
# 사용:  bash tick.sh <프로젝트 폴더>
#
# 하는 일  ① loop/STOP 이 있으면 아무것도 하지 않는다
#          ② 지금이 도는 시간대가 아니면 아무것도 하지 않는다 (TICK_HOURS)
#          ③ 돌 수 있는 READY(의존 작업이 모두 DONE)도, 남은 RUNNING(끊긴 바퀴)도 없으면 claude 를 부르지 않는다
#          ④ 오늘 돈 바퀴가 상한에 닿았으면 아무것도 하지 않는다 (TICK_MAX_LAPS)
#          ⑤ 다른 tick 이 돌고 있으면 겹쳐 돌지 않는다 (loop/.lock)
#          ⑥ claude -p "/orchestra-harness:lap" 을 한 번 실행하고 출력을 loop/runs/ 에 남긴다
#             TICK_MAX_MINUTES 를 넘기면 끊는다
#
# 환경변수
#   TICK_HOURS         도는 시간대 "시작-끝" (24시 기준, 끝 시각은 포함하지 않음). 예: 23-08, 09-18. 기본: 항상
#   TICK_MAX_MINUTES   한 바퀴의 시간 제한(분). 기본 90
#   TICK_MAX_LAPS      하루에 돌 바퀴 수의 상한. 기본: 없음
#   TICK_CLAUDE_ARGS   claude 에 더 넘길 인자 (공백으로 구분). 예: "--model sonnet"
#                      공백이 든 인자는 넘기지 못한다. 권한 규칙은 프로젝트의 .claude/settings.json 에 적는다.
#                      권한을 어디까지 열지는 사용자가 정한다.
#   TICK_PROMPT        실행할 프롬프트 (기본: /orchestra-harness:lap)
#   TICK_DRY_RUN=1     실행하지 않고 무엇을 할지만 출력한다
#
# 예 (cron, 30분마다. cron 의 PATH 는 좁으므로 claude 가 있는 곳을 적는다):
#   */30 * * * * PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:/usr/bin:/bin" TICK_HOURS=23-08 bash "$HOME/work/my-project/loop/tick.sh" "$HOME/work/my-project" >> "$HOME/work/my-project/loop/tick.log" 2>&1
#
# 종료코드: 0 = 돌았거나 돌 일이 없었다 · 2 = 사용법·환경 오류
#           3 = claude 는 끝났는데 loop/log.md 가 늘지 않았다 (바퀴가 돌지 않았다)
#           그 밖 = claude 의 종료코드 (시간 제한으로 끊기면 143)
set -u

if [ $# -lt 1 ]; then
  awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$0"
  exit 2
fi

proj="$1"
cd "$proj" 2>/dev/null || { echo "프로젝트 폴더가 없다: $proj" >&2; exit 2; }
[ -f loop/queue.md ] || { echo "loop/queue.md 가 없다. 먼저 loop 스킬로 루프를 세운다." >&2; exit 2; }

say() { echo "[tick $(date '+%Y-%m-%d %H:%M')] $*"; }
isnum() { case "$1" in ''|*[!0-9]*) return 1 ;; *) return 0 ;; esac; }

# ① 정지 스위치
[ -e loop/STOP ] && { say "STOP $(head -n 1 loop/STOP 2>/dev/null)"; exit 0; }

# ② 시간대. 형식이 틀리면 돌지 않는다.
if [ -n "${TICK_HOURS:-}" ]; then
  case "$TICK_HOURS" in
    [0-9]-[0-9]|[0-9]-[0-9][0-9]|[0-9][0-9]-[0-9]|[0-9][0-9]-[0-9][0-9]) ;;
    *) echo "TICK_HOURS 형식이 틀렸다 (예: 23-08): '$TICK_HOURS'" >&2; exit 2 ;;
  esac
  from=$((10#${TICK_HOURS%-*})); to=$((10#${TICK_HOURS#*-})); h=$((10#$(date +%H)))
  if [ "$from" -gt 23 ] || [ "$to" -gt 24 ] || [ "$from" -eq "$to" ]; then
    echo "TICK_HOURS 범위가 틀렸다 (시작 0-23, 끝 0-24, 둘은 달라야 한다): '$TICK_HOURS'" >&2; exit 2
  fi
  if [ "$from" -lt "$to" ]; then inwin=$([ "$h" -ge "$from" ] && [ "$h" -lt "$to" ] && echo 1 || echo 0)
  else inwin=$({ [ "$h" -ge "$from" ] || [ "$h" -lt "$to" ]; } && echo 1 || echo 0); fi
  [ "$inwin" = 1 ] || { say "시간대 밖 ($TICK_HOURS)"; exit 0; }
fi

# ③ 돌 수 있는 작업이 있나: READY 이고 deps 의 작업이 모두 DONE
runnable=$(awk -F'|' '
  /^## /   { id=$1; sub(/^## +/,"",id); sub(/ +$/,"",id); st=$2; gsub(/ /,"",st); state[id]=st; order[++n]=id; next }
  /^deps:/ { d=$0; sub(/^deps: */,"",d); deps[id]=d }
  END { for(i=1;i<=n;i++){ id=order[i]; if(state[id]!="READY") continue; ok=1; m=split(deps[id],a,/[ ,]+/)
          for(j=1;j<=m;j++) if(a[j] ~ /^T-/ && state[a[j]]!="DONE") ok=0
          if(ok){ print id; exit } }
        # 돌 수 있는 READY 는 없지만 RUNNING 이 남아 있으면 끊긴 바퀴일 수 있다. lap 이 보고 되돌린다.
        for(i=1;i<=n;i++) if(state[order[i]]=="RUNNING"){ print order[i] "(RUNNING)"; exit } }' loop/queue.md)
[ -n "$runnable" ] || { say "돌 수 있는 READY 없음 — 사람을 기다린다 (loop/REPORT.md)"; exit 0; }

# ④ 하루 상한
if [ -n "${TICK_MAX_LAPS:-}" ]; then
  isnum "$TICK_MAX_LAPS" || { echo "TICK_MAX_LAPS 는 숫자여야 한다: '$TICK_MAX_LAPS'" >&2; exit 2; }
  today=$(ls loop/runs 2>/dev/null | grep -c "^$(date +%Y%m%d)-")
  [ "$today" -lt "$TICK_MAX_LAPS" ] || { say "오늘 상한에 닿았다 ($today/$TICK_MAX_LAPS)"; exit 0; }
fi

max="${TICK_MAX_MINUTES:-90}"
isnum "$max" && [ "$max" -gt 0 ] || { echo "TICK_MAX_MINUTES 는 1 이상의 숫자여야 한다: '$max'" >&2; exit 2; }

prompt="${TICK_PROMPT:-/orchestra-harness:lap}"
cmd=(claude -p "$prompt")
if [ -n "${TICK_CLAUDE_ARGS:-}" ]; then
  extra=()
  read -r -a extra <<<"$TICK_CLAUDE_ARGS" || true
  if [ "${#extra[@]}" -gt 0 ]; then cmd+=("${extra[@]}"); fi
fi

if [ "${TICK_DRY_RUN:-}" = 1 ]; then
  say "DRY RUN ($runnable): $(printf '%q ' "${cmd[@]}")"
  exit 0
fi

command -v claude >/dev/null 2>&1 || { echo "claude 를 찾지 못했다. cron 이면 PATH 를 지정한다." >&2; exit 2; }

# ⑤ 겹쳐 돌지 않기. 잠금을 쥔 프로세스가 죽었거나 잠금이 시간 제한보다 오래됐으면 넘겨받는다.
lock="loop/.lock"
take_lock() { mkdir "$lock" 2>/dev/null && echo $$ > "$lock/pid"; }
if ! take_lock; then
  pid=$(cat "$lock/pid" 2>/dev/null || echo "")
  old=$(find "$lock" -maxdepth 0 -mmin +"$max" 2>/dev/null)
  if [ -z "$old" ]; then
    if [ -z "$pid" ]; then say "다른 tick 이 잠금을 잡는 중"; exit 0; fi
    if kill -0 "$pid" 2>/dev/null; then say "다른 tick 이 도는 중 (pid $pid)"; exit 0; fi
  fi
  say "죽었거나 오래된 잠금을 넘겨받는다 (pid ${pid:-?})"
  rm -rf "$lock"
  take_lock || { say "잠금을 넘겨받지 못했다"; exit 0; }
fi

cpid=""; wpid=""
cleanup() {
  [ -n "$wpid" ] && { pkill -P "$wpid" 2>/dev/null; kill "$wpid" 2>/dev/null; }
  [ -n "$cpid" ] && { pkill -P "$cpid" 2>/dev/null; kill "$cpid" 2>/dev/null; }
  rm -rf "$lock"
}
trap cleanup EXIT
trap 'exit 143' TERM INT HUP

# ⑥ 한 바퀴
mkdir -p loop/runs
out="loop/runs/$(date '+%Y%m%d-%H%M%S').log"
before=$(( $(wc -l < loop/log.md 2>/dev/null || echo 0) ))
say "한 바퀴 시작 ($runnable) → $out"
start=$(date +%s)
"${cmd[@]}" > "$out" 2>&1 < /dev/null &
cpid=$!
( sleep $((max * 60)); pkill -P "$cpid" 2>/dev/null; kill "$cpid" 2>/dev/null ) >/dev/null 2>&1 &
wpid=$!
wait "$cpid"; rc=$?
cpid=""
took=$(( $(date +%s) - start ))
after=$(( $(wc -l < loop/log.md 2>/dev/null || echo 0) ))

if [ "$rc" -ne 0 ] && [ "$took" -ge $((max * 60)) ]; then
  say "시간 제한 ${max}분을 넘겨 끊었다 (rc=$rc, ${took}s)"
elif [ "$rc" -eq 0 ] && [ "$after" -le "$before" ]; then
  say "claude 는 끝났는데 loop/log.md 가 늘지 않았다 — 바퀴가 돌지 않았다. $out 을 본다 (권한이 닫혀 있으면 이렇게 된다)"
  rc=3
else
  say "끝 (rc=$rc, ${took}s)"
fi
exit "$rc"
