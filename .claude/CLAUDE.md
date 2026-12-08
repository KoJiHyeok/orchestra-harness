# CLAUDE.md — orchestra-harness

## 한 줄
프로젝트를 시작하는 방식(묻기 → 짜기 → 나누기 → 돌리기 → 넘기기)을 담은 Claude Code 플러그인. 공개 리포다. 계획은 `PLAN.md`.

## 절대 규칙
1. **개인을 알 수 있는 정보와 특정 대회·기관 이름을 넣지 않는다.** 사례는 숫자와 과정만 적는다.
2. 직접 돌려 보지 않은 것을 "된다"고 쓰지 않는다. README의 "확인한 환경"에는 실제로 확인한 것만 적는다.
3. 스킬 본문은 짧게 둔다(SKILL.md 100줄 이내). 길어지면 `templates/`나 `docs/`로 뺀다.
4. 고친 뒤에는 아래 두 가지를 돌린다. 하나라도 실패하면 커밋하지 않는다.
   ```bash
   claude plugin validate --strict .
   bash tests/git-add-guard.test.sh
   ```
5. git은 `git -C <이 폴더의 절대 경로>`로 대상을 밝히고, 바꾼 파일만 스테이징한다. (이 리포의 훅이 막는 바로 그것이다)
6. 가드 훅을 고치면 `tests/git-add-guard.test.sh`에 막아야 할 입력과 통과해야 할 입력을 함께 더한다.

## 구조
| 경로 | 무엇 |
|---|---|
| `.claude-plugin/` | `plugin.json`(플러그인) · `marketplace.json`(이 리포를 마켓플레이스로) |
| `.claude/CLAUDE.md` | 이 파일. 플러그인 루트에 두면 `validate --strict`가 경고를 낸다 |
| `skills/<이름>/SKILL.md` | 스킬 6개. 템플릿은 각 스킬의 `templates/` |
| `agents/*.md` | 역할 에이전트 5개 |
| `hooks/` | `hooks.json` + `git-add-guard.js` |
| `scripts/` | `pane.sh`(herdr) · `wait-quiet.sh` |
| `docs/` | 흐름 상세 · 실제 기록 |

## 고칠 때
- 스킬의 규칙을 바꾸면 README의 표와 `docs/workflow.md`도 같이 본다. 세 곳이 어긋나기 쉽다.
- 동작이 바뀌면 `plugin.json`과 `marketplace.json`의 `version`을 함께 올린다.
- 모든 사용자에게 해당하는 교훈만 `skills/plan/templates/PLAN.md`의 "운영 규칙" 표에 넣는다. 개인의 교훈은 각자의 `~/.claude/orchestra-harness/rules.md`에 쌓인다.
- 멈추는 곳(★)은 넷이다: 방향 합의 · 구조 승인 · 컨셉 승인 · 제출. 문서 어디서든 이 수와 이름을 맞춘다.
