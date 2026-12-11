#!/usr/bin/env bash
# cross-model-nudge.js 시험: 알려야 할 입력과 조용해야 할 입력.
set -u
cd "$(dirname "$0")/.."
pass=0; fail=0

check() { # <기대: say|quiet> <설명> <json>
  local want="$1" name="$2" json="$3"
  local got
  got=$(printf '%s' "$json" | NODE_TEST_AGY=1 node -e '
    const { decide } = require("./hooks/cross-model-nudge.js");
    let b=""; process.stdin.on("data",c=>b+=c).on("end",()=>{
      const r = decide(JSON.parse(b), process.env.NODE_TEST_AGY === "1");
      process.stdout.write(r ? "say" : "quiet");
    });')
  if [ "$got" = "$want" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL ($want, got $got): $name"; fi
}

check say   "plugin fact-checker"  '{"tool_name":"Agent","tool_input":{"subagent_type":"orchestra-harness:fact-checker","description":"x","prompt":"p"}}'
check say   "project judge-b"      '{"tool_name":"Agent","tool_input":{"subagent_type":"judge-b","description":"x","prompt":"p"}}'
check say   "reviewer"             '{"tool_name":"Agent","tool_input":{"subagent_type":"reviewer","description":"x","prompt":"p"}}'
check say   "judge.a"              '{"tool_name":"Task","tool_input":{"subagent_type":"judge.a","description":"x","prompt":"p"}}'
check say   "general + 심사 설명"  '{"tool_name":"Agent","tool_input":{"subagent_type":"general-purpose","description":"제안서 모의 심사","prompt":"p"}}'
check say   "general + review"     '{"tool_name":"Agent","tool_input":{"description":"Code review of diff","prompt":"p"}}'
check quiet "maker"                '{"tool_name":"Agent","tool_input":{"subagent_type":"maker","description":"초안 작성","prompt":"p"}}'
check quiet "researcher"           '{"tool_name":"Agent","tool_input":{"subagent_type":"researcher","description":"자료 조사","prompt":"p"}}'
check quiet "Explore"              '{"tool_name":"Agent","tool_input":{"subagent_type":"Explore","description":"find files","prompt":"p"}}'
check quiet "already cross"        '{"tool_name":"Agent","tool_input":{"subagent_type":"judge","description":"x","prompt":"run cross-review.sh judge"}}'
check quiet "Bash tool"            '{"tool_name":"Bash","tool_input":{"command":"echo judge"}}'
check quiet "empty input"          '{}'

# agy 가 없으면 조용하다
got=$(printf '%s' '{"tool_name":"Agent","tool_input":{"subagent_type":"judge"}}' | node -e '
  const { decide } = require("./hooks/cross-model-nudge.js");
  let b=""; process.stdin.on("data",c=>b+=c).on("end",()=>process.stdout.write(decide(JSON.parse(b), false) ? "say" : "quiet"));')
if [ "$got" = quiet ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: no agy should be quiet"; fi

# 끄기 스위치
got=$(printf '%s' '{"tool_name":"Agent","tool_input":{"subagent_type":"judge"}}' | ORCHESTRA_CROSS_NUDGE=off node -e '
  const { decide } = require("./hooks/cross-model-nudge.js");
  let b=""; process.stdin.on("data",c=>b+=c).on("end",()=>process.stdout.write(decide(JSON.parse(b), true) ? "say" : "quiet"));')
if [ "$got" = quiet ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: off switch"; fi

# 실제 실행: 잘못된 JSON에도 종료코드 0, 출력 형식
printf 'not json' | node hooks/cross-model-nudge.js >/dev/null; rc=$?
if [ "$rc" = 0 ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: bad json rc=$rc"; fi

echo "cross-model-nudge: $pass passed, $fail failed"
[ "$fail" = 0 ]
