#!/usr/bin/env node
// PreToolUse(Agent) 훅: 검증·심사 역할의 서브에이전트를 띄울 때, 다른 계열 모델(agy → Gemini 4 Neon)로
// 검증자 한 자리를 같이 채우라고 orchestrator 에게 알린다. 막지 않는다. 알리기만 한다.
// 조건: agy 가 PATH 에 있고, 띄우는 에이전트가 검증 역할로 보일 때.
// 끄기: Claude Code 를 띄우기 전 환경에 ORCHESTRA_CROSS_NUDGE=off
'use strict';
const fs = require('fs');
const path = require('path');

const ROLE = /^(fact-?check(er)?|judge|reviewer|review|verifier|checker|external)([-_.][\w.-]*)?$/i;
const DESC = /(검증|심사|채점|대조|리뷰|fact-?check|review|judge|verif)/i;

function onPath(bin) {
  return (process.env.PATH || '').split(path.delimiter).some((d) => {
    try { fs.accessSync(path.join(d, bin), fs.constants.X_OK); return true; } catch { return false; }
  });
}

function scriptPath() {
  const roots = [process.env.CLAUDE_PLUGIN_ROOT, process.env.ORCHESTRA_HARNESS_ROOT, path.resolve(__dirname, '..')];
  for (const r of roots) {
    if (r && fs.existsSync(path.join(r, 'scripts', 'cross-review.sh'))) return path.join(r, 'scripts', 'cross-review.sh');
  }
  return 'orchestra-harness/scripts/cross-review.sh';
}

function decide(input, hasAgy) {
  if (process.env.ORCHESTRA_CROSS_NUDGE === 'off' || !hasAgy) return null;
  if (!['Agent', 'Task'].includes(input.tool_name)) return null;
  const ti = input.tool_input || {};
  const type = String(ti.subagent_type || '').split(':').pop();
  const prompt = String(ti.prompt || '');
  if (/cross-review\.sh|gemini-4-neon/.test(prompt)) return null; // 이미 다른 계열로 돌리는 중
  if (!ROLE.test(type) && !DESC.test(String(ti.description || ''))) return null;
  return [
    '[cross-model] 검증·심사 역할을 띄우고 있다. 같은 모델은 같은 곳을 놓치므로, 이 작업의 검증자 가운데 한 자리를',
    `다른 계열 모델로 채운다: \`bash ${scriptPath()} <role> <brief.md> <reviews/...md>\` (기본 gemini-4-neon, 읽기 전용,`,
    '결과 파일은 스크립트가 쓴다. 30초~수 분 걸리니 run_in_background 로). 같은 브리프를 쓰고 결과는 서로 보지 않게 한다.',
    '만드는 역할에는 쓰지 않는다. 이미 Neon 검증자가 있거나, 사용자가 빼라고 했거나, 한 줄짜리 확인이면 무시한다.',
    '종료코드 2(한도·인증 실패)면 Claude 검증자만으로 진행하고 그렇게 보고한다.',
  ].join('\n');
}

if (require.main === module) {
  let buf = '';
  process.stdin.on('data', (c) => { buf += c; });
  process.stdin.on('end', () => {
    let input = {};
    try { input = JSON.parse(buf || '{}'); } catch { process.exit(0); }
    const msg = decide(input, onPath('agy'));
    if (msg) {
      process.stdout.write(JSON.stringify({
        hookSpecificOutput: { hookEventName: 'PreToolUse', additionalContext: msg },
      }));
    }
    process.exit(0);
  });
}

module.exports = { decide };
