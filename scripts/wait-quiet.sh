#!/usr/bin/env bash
# 파일에 내용이 생기고, 그 뒤 <quiet>초 동안 바뀌지 않을 때까지 기다린다.
# pane 으로 띄운 에이전트가 산출물을 다 썼는지 가늠하는 데 쓴다.
#
# 사용:  bash wait-quiet.sh <file> [quiet_seconds=120] [timeout_seconds=3600]
# 종료코드: 0 = 조용해짐 · 1 = 시간 초과 또는 사용법 오류
#
# 주의  · 빈 파일은 "아직 안 썼다"로 본다.
#       · 이미 있던 파일을 고쳐 쓰는 일(고치는 바퀴)에는 맞지 않는다. 그때는 pane 화면을 읽어 확인한다.
#       · 조용함은 끝남과 다르다. 승인 창에서 멈춰 있어도 조용하다.
#         조용해지면 pane 화면을 읽어 끝났는지 본 뒤에 닫는다.
#
# 백그라운드로 돌리고 끝났다는 알림을 받는다. 앞에서 기다리며 세션을 붙잡지 않는다.
set -u

[ $# -ge 1 ] || { awk 'NR>1 && /^#/ { sub(/^# ?/, ""); print; next } NR>1 { exit }' "$0"; exit 1; }
f="$1"; quiet="${2:-120}"; timeout="${3:-3600}"

mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null; }

start=$(date +%s)
while :; do
  now=$(date +%s)
  if [ -s "$f" ]; then
    m=$(mtime "$f")
    if [ -n "$m" ] && [ $((now - m)) -ge "$quiet" ]; then
      echo "quiet: $f ($(wc -c < "$f" | tr -d ' ') bytes, ${quiet}s 동안 변화 없음)"
      exit 0
    fi
  fi
  if [ $((now - start)) -ge "$timeout" ]; then
    echo "timeout: $f (${timeout}s)"
    exit 1
  fi
  sleep 5
done
