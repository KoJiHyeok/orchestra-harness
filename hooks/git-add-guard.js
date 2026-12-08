#!/usr/bin/env node
// PreToolUse(Bash) 가드: 대상 리포를 밝히지 않은 일괄 스테이징을 막는다.
//
// 막는 것   git add -A | --all | -u | . | ..      git stage …      git commit -a | -am | --all | <.>
// 통과      · 절대 경로로 대상을 밝힌 것: git -C /abs/repo add -A   (~/…, $HOME/… 포함)
//           · 파일이나 폴더를 밝힌 것:    git add README.md docs/   git add -A docs/
//           · 올리지 않는 미리 보기:      git add -n .
// 통과 아님 git -C . add -A,  git -C "$PWD" add -A,  상대 경로 — 현재 폴더에 그대로 기대므로 대상을 밝힌 것이 아니다.
//
// 이유      에이전트는 여러 리포를 오가고, 셸의 현재 폴더는 도구 호출 사이에 초기화될 수 있다.
//           한 리포에 쓰려던 `git add -A` 가 다른 리포에서 실행되면, 일부러 커밋하지 않고
//           두던 파일까지 함께 올라간다. 이 훅은 그 실제 사고 뒤에 만들었다.
//
// 한계      실수를 막는 장치이지 보안 경계가 아니다. 변수($A), git 별칭, xargs 로 넘긴 인자,
//           큰따옴표 안의 명령 치환은 보지 못한다.
//
// 끄기      훅 프로세스의 환경에 ORCHESTRA_GIT_GUARD=off (Claude Code 를 띄우기 전의 셸, 또는 settings.json 의 env).
//           명령 앞에 붙이는 것으로는 꺼지지 않는다. (GIT_ADD_GUARD 는 예전 이름으로, 같은 뜻이다)
//
// 종료코드 2 = 차단(stderr 가 Claude 에게 전달됨). 그 외 = 통과.
// 스크립트 자체의 오류로는 절대 막지 않는다(항상 0 으로 끝난다).

'use strict';

const SHELLS = new Set(['bash', 'sh', 'zsh', 'dash']);
const WRAPPERS = new Set(['sudo', 'time', 'command', 'env', 'xargs', 'nohup', 'exec', 'builtin', 'nice']);
const PREFIX_WORDS = new Set(['{', '!', 'if', 'then', 'else', 'elif', 'do', 'while', 'until']);
const GIT_VALUE_OPTS = new Set(['-c', '--namespace', '--config-env', '--super-prefix']);
const COMMIT_SHORT_VALUE = new Set(['m', 'F', 'C', 'c', 't']);
const COMMIT_LONG_VALUE = new Set([
  '--message', '--file', '--author', '--date', '--reuse-message', '--reedit-message',
  '--fixup', '--squash', '--template', '--cleanup', '--trailer', '--pathspec-from-file',
]);
const ADD_LONG_VALUE = new Set(['--chmod', '--pathspec-from-file']);

const base = (t) => String(t).split(/[\\/]/).pop().replace(/\.exe$/i, '');
const isAssignment = (t) => /^[A-Za-z_][A-Za-z0-9_]*=/.test(t);
const isPwd = (v) => /^\$(\{PWD\}|PWD|\(pwd\))/.test(v);

// 대상을 밝혔다고 볼 수 있는 값: 절대 경로, ~, 드라이브 문자, $변수(단 $PWD 는 제외)
const explicitTarget = (v) =>
  typeof v === 'string' && /^(\/|~|[A-Za-z]:[\\/]|\$)/.test(v) && !isPwd(v);

// 현재 폴더 전체(또는 그 위)를 가리키는 경로
const blanketPath = (a) =>
  a === '.' || a === './' || a === '..' || a === '../' || a === './.' || a === '*' || a === './*' ||
  a.startsWith(':/') || a.startsWith(':(top') || /^\$(\{PWD\}|PWD|\(pwd\))\/?$/.test(a);

const longPrefix = (a, full) => a.length >= 4 && full.startsWith(a);

function stripHeredocs(cmd) {
  // heredoc 본문은 보통 셸 명령이 아니라 글이므로 검사에서 뺀다.
  // 단, 셸에 먹이는 heredoc(bash <<EOF)의 본문은 명령이므로 남긴다.
  const re = /^([^\n]*?)<<-?[ \t]*(['"]?)([A-Za-z_][\w-]*)\2([^\n]*)\n(?:([\s\S]*?)\n)?[ \t]*\3(?=\n|$)/gm;
  return cmd.replace(re, (m, before, q, delim, rest, body) => {
    const feedsShell = /(^|[;&|]\s*)(sudo\s+)?(bash|sh|zsh|dash)(\s+-\w+)*\s*$/.test(before);
    return before + ' ' + rest + (feedsShell ? '\n' + (body || '') : '');
  });
}

function splitCommands(cmd) {
  // 따옴표를 존중하면서 ; & | ( ) { } 줄바꿈 기준으로 "단순 명령" 단위로 나눈다.
  // 따옴표 밖의 $( … ) 는 한 토큰으로 두고, 그 안은 nested 로 따로 검사한다.
  const commands = [];
  const nested = [];
  let tokens = [];
  let cur = '';
  let has = false;
  let quote = null; // "'" | '"' | "$'"
  let skipNext = false; // 리다이렉트의 대상(> file)은 인자가 아니므로 버린다
  const pushTok = () => {
    if (has) { if (skipNext) skipNext = false; else tokens.push(cur); }
    cur = ''; has = false;
  };
  const pushCmd = () => { pushTok(); skipNext = false; if (tokens.length) commands.push(tokens); tokens = []; };

  for (let i = 0; i < cmd.length; i++) {
    const ch = cmd[i];
    if (quote === "'") {
      if (ch === "'") quote = null; else cur += ch;
    } else if (quote === "$'") {
      if (ch === '\\' && i + 1 < cmd.length) cur += cmd[++i];
      else if (ch === "'") quote = null;
      else cur += ch;
    } else if (quote === '"') {
      if (ch === '"') quote = null;
      else if (ch === '\\' && i + 1 < cmd.length) cur += cmd[++i];
      else cur += ch;
    } else if (ch === '$' && cmd[i + 1] === "'") {
      quote = "$'"; has = true; i++;
    } else if (ch === '$' && cmd[i + 1] === '(') {
      let depth = 0;
      let j = i + 1;
      for (; j < cmd.length; j++) {
        if (cmd[j] === '(') depth++;
        else if (cmd[j] === ')' && --depth === 0) break;
      }
      nested.push(cmd.slice(i + 2, j));
      cur += cmd.slice(i, j + 1); has = true; i = j;
    } else if (ch === "'" || ch === '"') {
      quote = ch; has = true;
    } else if (ch === '\\' && i + 1 < cmd.length) {
      if (cmd[i + 1] === '\n') i++; else { cur += cmd[++i]; has = true; }
    } else if (ch === '#' && !has) {
      while (i + 1 < cmd.length && cmd[i + 1] !== '\n') i++; // 주석은 줄 끝까지 버린다
    } else if (';&|()\n`'.includes(ch)) {
      pushCmd();
    } else if (ch === '>' || ch === '<') {
      if (has && /^\d+$/.test(cur)) { cur = ''; has = false; } // 2> 의 파일 디스크립터 번호
      pushTok();
      while (i + 1 < cmd.length && '>&|'.includes(cmd[i + 1])) i++; // >>  >&  >|
      skipNext = true;
    } else if (ch === ' ' || ch === '\t' || ch === '\r') {
      pushTok();
    } else {
      cur += ch; has = true;
    }
  }
  pushCmd();
  return { commands, nested };
}

function checkAdd(rest, sub) {
  let all = false;
  let dry = false;
  let afterDD = false;
  const paths = [];
  for (let k = 0; k < rest.length; k++) {
    const a = rest[k];
    if (afterDD) { paths.push(a); continue; }
    if (a === '--') { afterDD = true; continue; }
    if (a.startsWith('--')) {
      const n = a.split('=')[0];
      if (longPrefix(n, '--all') || longPrefix(n, '--update') || longPrefix(n, '--no-ignore-removal')) all = true;
      else if (longPrefix(n, '--dry-run')) dry = true;
      else if (ADD_LONG_VALUE.has(n) && !a.includes('=')) k++;
      continue;
    }
    if (a.startsWith('-') && a.length > 1) {
      if (/[Au]/.test(a)) all = true;
      if (a.includes('n')) dry = true;
      continue;
    }
    paths.push(a);
  }
  if (dry) return null;
  const blanket = paths.find(blanketPath);
  if (blanket !== undefined) return `git ${sub} ${blanket}`;
  if (all && paths.length === 0) return `git ${sub} -A`;
  return null;
}

function checkCommit(rest) {
  let all = false;
  let afterDD = false;
  const paths = [];
  for (let k = 0; k < rest.length; k++) {
    const a = rest[k];
    if (afterDD) { paths.push(a); continue; }
    if (a === '--') { afterDD = true; continue; }
    if (a.startsWith('--')) {
      const n = a.split('=')[0];
      if (n === '--all') all = true;
      else if (COMMIT_LONG_VALUE.has(n) && !a.includes('=')) k++;
      continue;
    }
    if (a.startsWith('-') && a.length > 1) {
      for (let x = 1; x < a.length; x++) {
        const c = a[x];
        if (c === 'a') all = true;
        if (COMMIT_SHORT_VALUE.has(c)) { if (x === a.length - 1) k++; break; } // 값이 붙어 있거나 다음 토큰이다
        if (c === 'u' || c === 'S') break;                                     // 붙여 쓰는 선택 값
      }
      continue;
    }
    paths.push(a);
  }
  if (all) return 'git commit -a';
  const blanket = paths.find(blanketPath);
  if (blanket !== undefined) return `git commit ${blanket}`;
  return null;
}

function checkGit(tokens, i, envTarget) {
  let hasTarget = envTarget;
  let j = i + 1;
  for (; j < tokens.length; j++) {
    const o = tokens[j];
    if (o === '-C' || o === '--git-dir' || o === '--work-tree') {
      if (explicitTarget(tokens[j + 1])) hasTarget = true;
      j++;
    } else if (o.startsWith('--git-dir=') || o.startsWith('--work-tree=')) {
      if (explicitTarget(o.slice(o.indexOf('=') + 1))) hasTarget = true;
    } else if (GIT_VALUE_OPTS.has(o)) {
      j++;
    } else if (!o.startsWith('-')) {
      break;
    }
  }
  if (hasTarget) return null;
  const sub = tokens[j];
  const rest = tokens.slice(j + 1);
  if (sub === 'add' || sub === 'stage') return checkAdd(rest, sub);
  if (sub === 'commit') return checkCommit(rest);
  return null;
}

function checkShell(tokens, i, depth) {
  // bash -c "…" / sh -lc '…' 의 문자열 인자를 한 번 더 검사한다.
  for (let k = i + 1; k < tokens.length; k++) {
    if (/^-[A-Za-z]*c$/.test(tokens[k])) return checkString(tokens[k + 1] || '', depth + 1);
  }
  return null;
}

function checkCommand(tokens, depth) {
  let i = 0;
  let envTarget = false;
  while (i < tokens.length && (PREFIX_WORDS.has(tokens[i]) || isAssignment(tokens[i]))) {
    const m = /^GIT_(DIR|WORK_TREE)=(.*)$/.exec(tokens[i]);
    if (m && explicitTarget(m[2])) envTarget = true;
    i++;
  }
  if (i >= tokens.length) return null;

  let name = base(tokens[i]);
  if (WRAPPERS.has(name)) {
    // sudo -u me git …, time git …, env A=1 git … : 감싼 명령에서 git 이나 셸을 찾는다
    const k = tokens.findIndex((t, idx) => idx > i && (base(t) === 'git' || SHELLS.has(base(t)) || t === 'eval'));
    if (k < 0) return null;
    i = k;
    name = base(tokens[i]);
  }
  if (SHELLS.has(name)) return checkShell(tokens, i, depth);
  if (name === 'eval') return checkString(tokens.slice(i + 1).join(' '), depth + 1);
  if (name !== 'git') return null; // 명령 자리에 있는 git 만 본다 (echo git add -A 는 지나간다)
  return checkGit(tokens, i, envTarget);
}

function checkString(str, depth) {
  if (depth > 4 || typeof str !== 'string' || !str.includes('git')) return null;
  const { commands, nested } = splitCommands(stripHeredocs(str));
  for (const tokens of commands) {
    const hit = checkCommand(tokens, depth);
    if (hit) return hit;
  }
  for (const inner of nested) {
    const hit = checkString(inner, depth + 1);
    if (hit) return hit;
  }
  return null;
}

function main(raw) {
  const off = (process.env.ORCHESTRA_GIT_GUARD || process.env.GIT_ADD_GUARD || '').toLowerCase();
  if (off === 'off') return 0;
  const input = JSON.parse(raw || '{}');
  const command = input && input.tool_input && input.tool_input.command;
  const hit = checkString(command, 0);
  if (!hit) return 0;
  process.stderr.write(
    `[git-add-guard] 차단: 대상 리포를 밝히지 않은 일괄 스테이징입니다 (${hit}).\n` +
    `현재 cwd: ${input.cwd || process.cwd()}\n` +
    '셸 cwd 는 호출 사이에 초기화될 수 있어, 의도한 리포가 아닌 곳에서 실행될 수 있습니다.\n' +
    '다시 실행할 형태: git -C <리포의 절대 경로> add <바꾼 파일 경로…>  →  git -C <리포의 절대 경로> commit -m "…"\n' +
    '-C 에는 절대 경로(/…, ~/…, $HOME/…)를 씁니다. `-C .` 이나 `-C "$PWD"`, 상대 경로는 대상을 밝힌 것으로 치지 않습니다.\n' +
    '(리포 전체를 올리는 것이 맞다면 git -C <절대 경로> add -A 는 통과합니다. 먼저 git -C <절대 경로> status 로 딸려 가는 파일을 확인하세요.)\n'
  );
  return 2;
}

let data = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (c) => { data += c; });
process.stdin.on('end', () => {
  let code = 0;
  try { code = main(data); } catch (_) { code = 0; }
  process.exit(code);
});
