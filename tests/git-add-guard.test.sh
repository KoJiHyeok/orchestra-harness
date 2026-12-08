#!/usr/bin/env bash
# hooks/git-add-guard.js 테스트. 필요: node, jq
# 사용: bash tests/git-add-guard.test.sh   (실패가 하나라도 있으면 종료코드 1)
#
# 이 파일은 직접 실행한다. 아래 줄을 에이전트의 Bash 호출에 그대로 붙여 넣으면
# 가드가 그 호출 자체를 검사하므로 막힐 수 있다.
set -u
G="$(cd "$(dirname "$0")/.." && pwd)/hooks/git-add-guard.js"
pass=0; fail=0

t() { # t <기대 종료코드> <Bash 도구에 들어올 명령 문자열>
  printf '%s' "$2" | jq -Rs '{tool_name:"Bash",cwd:"/x/y",tool_input:{command:.}}' | node "$G" 2>/dev/null
  rc=$?
  if [ "$rc" = "$1" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL want=$1 got=$rc :: $2"; fi
}

# ─── 막아야 하는 것 (2) ───────────────────────────────────────────
# 기본형
t 2 'git add -A'
t 2 'git add --all'
t 2 'git add .'
t 2 'git add -u'
t 2 'git add -Av'
t 2 'git commit -am "msg"'
t 2 'git commit -a -m "msg"'
t 2 'git commit --all -m x'
# 다른 명령과 이어진 것
t 2 'cd ~/work/notes && git add -A && git commit -m "x"'
t 2 'git status; git add .'
t 2 $'cd repo\ngit add -A'
t 2 'git -C /a add f.md && git add -A'
t 2 'git add -A # all'
# 앞에 무언가 붙은 것
t 2 'FOO=1 git add -A'
t 2 '/usr/bin/git add -A'
t 2 'git --no-pager add -A'
t 2 'git -c user.name=x add -A'
t 2 'git --namespace foo add -A'
t 2 'time git add -A'
t 2 'sudo -u me git add .'
# 대상을 밝힌 척하지만 현재 폴더에 기대는 것
t 2 'git -C . add -A'
t 2 'git -C "$PWD" add -A'
t 2 'git -C sub/dir add -A'
t 2 'git --git-dir=.git --work-tree=. add -A'
# 같은 뜻의 다른 표기
t 2 'git stage -A'
t 2 'git stage .'
t 2 'git add --al'
t 2 'git add --upd'
t 2 'git add ./.'
t 2 'git add ..'
t 2 'git add "$PWD"'
t 2 'git add $(pwd)'
t 2 'git add ./*'
t 2 'git add -- :/.'
t 2 "git add ':(top)'"
t 2 'git commit -m x .'
# 리다이렉트가 붙은 것
t 2 'git add -A>/dev/null'
t 2 'git add .>/dev/null 2>&1'
t 2 'git add -A 2>/dev/null'
t 2 'git add -A >> log.txt 2>&1'
# 셸 안의 셸
t 2 'bash -c "git add -A"'
t 2 "sh -c 'git add .'"
t 2 'eval "git add -A"'
t 2 $'bash <<EOF\ngit add -A\nEOF'
t 2 'echo "$(date)" && x=$(git add -A)'

# ─── 통과해야 하는 것 (0) ─────────────────────────────────────────
# 대상을 절대 경로로 밝힌 것
t 0 'git -C ~/work/notes add -A'
t 0 'git -C "$HOME/work/notes" add -A'
t 0 'git -C /abs/repo add . && git -C /abs/repo commit -am x'
t 0 'git -C ~/work/notes add LOG.md && git -C ~/work/notes commit -m "x" && git -C ~/work/notes push'
t 0 'git --git-dir=/a/.git --work-tree=/a add -A'
t 0 'GIT_DIR=/a/.git GIT_WORK_TREE=/a git add -A'
# 파일이나 폴더를 밝힌 것
t 0 'git add LOG.md docs/plan.md'
t 0 'git add src/'
t 0 'git add src/ > /dev/null 2>&1'
t 0 'git status > .'
t 0 'git add .gitignore'
t 0 'git add ./README.md'
t 0 'git add -u src/'
t 0 'git add -A docs/'
t 0 'git commit -m fix -- a.txt'
# 올리지 않는 미리 보기
t 0 'git add -n .'
t 0 'git add --dry-run -A'
# 커밋 메시지와 옵션의 값
t 0 'git commit -m "fix a bug"'
t 0 'git commit --amend -m "x"'
t 0 'git commit --amend --no-edit'
t 0 'git commit --allow-empty -m x'
t 0 'git commit -m "stop using git add -A everywhere"'
t 0 'git commit -mcleanup'
t 0 'git commit -m "-a"'
t 0 'git commit -m x -uall'
t 0 'git commit --author="A <a@b.c>" -m x'
# add 도 commit 도 아닌 것
t 0 'git status -sb'
t 0 'git log --all --oneline'
t 0 'git diff -- .'
t 0 'git tag -a v0.1.0 -m release'
t 0 'git stash push -a'
t 0 'git worktree add -b u ../wt'
t 0 'ls -la'
# 명령이 아니라 글인 것
t 0 'grep -rn "git add -A" ~/notes'
t 0 'echo git add -A 는 금지'
t 0 $'# git add -A 는 쓰지 않는다\ngit add README.md'
t 0 'git status   # 다음에 git add . 하지 말 것'
t 0 "ssh host 'git add -A'"
t 0 $'python3 - <<\'EOF\'\nprint("git add -A && git commit")\nEOF'
t 0 $'cat > note.md <<EOF\n- `git add -A` 를 쓰지 않는다\nEOF\ngit -C /a add note.md'
t 0 $'cat > NOTE.md <<\'END-NOTE\'\n- git add -A 는 쓰지 않는다\nEND-NOTE'
t 0 $'git -C /a commit -m "$(cat <<\'EOF\'\ndocs: git add -A 대신 파일을 밝힌다\nEOF\n)"'
t 0 'echo "it'"'"'s fine" && git add a.txt'
t 0 "printf '%s\n' \$'it\\'s git add -A in a string'"

# ─── 잘못된 입력은 통과 (스크립트 오류로 막지 않는다) ─────────────
echo 'not json' | node "$G"; [ $? = 0 ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL bad json should pass"; }
printf '' | node "$G";        [ $? = 0 ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL empty input should pass"; }

# ─── 끄기 스위치: 훅 프로세스의 환경에 있어야 꺼진다 ──────────────
echo '{"tool_input":{"command":"git add -A"}}' | ORCHESTRA_GIT_GUARD=off node "$G" 2>/dev/null
[ $? = 0 ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL off switch"; }
echo '{"tool_input":{"command":"ORCHESTRA_GIT_GUARD=off git add -A"}}' | node "$G" 2>/dev/null
[ $? = 2 ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL inline off must not disable"; }

echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
