# CLAUDE.md — orchestra-harness

## 한 줄
프로젝트를 시작해 에이전트가 계속 도는 루프 위에 올려놓는 Claude Code 플러그인. 세우기(묻기 → 짜기 → 나누기 → 루프 세우기) 한 번, 돌기(한 바퀴) 계속. 공개 리포다. 계획은 `PLAN.md`.

## 절대 규칙
1. **개인을 알 수 있는 정보와 특정 대회·기관 이름을 넣지 않는다.** 사례는 과정만 적는다.
2. 직접 돌려 보지 않은 것을 "된다"고 쓰지 않는다. README의 "확인한 환경"에는 실제로 확인한 것만 적는다.
3. 스킬 본문은 짧게 둔다(SKILL.md 100줄 이내). 길어지면 `templates/`나 `docs/`로 뺀다.
4. 고친 뒤에는 아래 두 가지를 돌린다. 하나라도 실패하면 커밋하지 않는다.
   ```bash
   claude plugin validate --strict .
   bash tests/git-add-guard.test.sh
   bash tests/cross-model-nudge.test.sh
   ```
5. git은 `git -C <이 폴더의 절대 경로>`로 대상을 밝히고, 바꾼 파일만 스테이징한다. (이 리포의 훅이 막는 바로 그것이다)
6. 가드 훅을 고치면 `tests/git-add-guard.test.sh`에 막아야 할 입력과 통과해야 할 입력을 함께 더한다.

## 구조
| 경로 | 무엇 |
|---|---|
| `.claude-plugin/` | `plugin.json`(플러그인) · `marketplace.json`(이 리포를 마켓플레이스로) |
| `.claude/CLAUDE.md` | 이 파일. 플러그인 루트에 두면 `validate --strict`가 경고를 낸다 |
| `skills/<이름>/SKILL.md` | 스킬 7개: `start` `interview` `plan` `roles` `loop` `lap` `handoff`. 템플릿은 각 스킬의 `templates/` |
| `agents/*.md` | 역할 에이전트 5개 |
| `hooks/` | `hooks.json` + `git-add-guard.js` + `cross-model-nudge.js`(검증 에이전트를 띄울 때 다른 계열 모델 검증자를 알림) |
| `scripts/` | `tick.sh`(예약 실행. 프로젝트의 `loop/tick.sh`로 복사해 쓴다) · `pane.sh`(herdr) · `wait-quiet.sh` · `cross-review.sh`(agy로 다른 계열 모델 검증자) |
| `docs/` | 흐름 상세 · 실제 기록 |

## 고칠 때
- **루프가 중심이다.** 새 기능이 "다음 바퀴가 사람 없이 도는 것"에 어떻게 기여하는지 설명할 수 없으면 넣지 않는다.
- `lap`은 세션 기억에 기대지 않는다. 바퀴 사이에 넘어가야 하는 것은 전부 `loop/`의 파일에 있어야 한다. 이 성질을 깨는 변경은 예약 실행을 깬다.
- `lap`을 고치면 시험 프로젝트에서 `scripts/tick.sh`로 한 바퀴를 실제로 돌려 본다.
- 스킬의 규칙을 바꾸면 README의 표와 `docs/workflow.md`도 같이 본다. 세 곳이 어긋나기 쉽다.
- 동작이 바뀌면 `plugin.json`과 `marketplace.json`의 `version`을 함께 올린다.
- `README.en.md`는 한국어 README의 줄인 판이다. 수·이름·확인한 것이 바뀌면 같이 고친다.
- `.claude-plugin/icon.png`은 플러그인 디렉터리에 처음 저장할 때 한 번만 쓰인다. 나중에 바꿔도 목록 아이콘은 바뀌지 않는다.
- **플러그인 디렉터리(claude.ai/directory)에는 지금 구성으로 올릴 수 없다**(2026-12-08 포털 검증). 인증(Verified)되지 않은 계정은 명령 훅, 허용 목록 밖의 파일(스크립트, `CLAUDE.md` 등), `plugin.json`의 모르는 필드가 차단된다. 로컬 `validate`가 권하는 `network.hosts`도 포털에서는 차단이라 넣지 않는다. 올리려면 스킬과 에이전트만 든 폴더를 따로 두거나 인증을 받아야 한다. 배포는 이 리포의 마켓플레이스(`marketplace.json`)로 한다.
- 모든 사용자에게 해당하는 교훈만 `skills/plan/templates/PLAN.md`의 "운영 규칙" 표에 넣는다. 개인의 교훈은 각자의 `~/.claude/orchestra-harness/rules.md`에 쌓인다.
- 승인 지점(★)은 둘이다: 방향 합의 · 구조와 루프 승인. 도는 동안은 큐의 `PROPOSED`·`BLOCKED`가 문이다. 문서 어디서든 이 수와 이름을 맞춘다.
- 루프가 서는 것은 둘뿐이다: `loop/STOP`, 돌 수 있는 `READY` 없음. `BLOCKED`는 알리는 것이지 서는 조건이 아니다.
- 스킬끼리 넘길 때는 `orchestra-harness:<이름>`으로 쓴다. 접두사 없는 `loop`는 Claude Code의 내장 명령이다.
- 큐의 상태 이름(`PROPOSED` `READY` `RUNNING` `DONE` `BLOCKED` `DROPPED`)과 판정 이름(`PASS` `FIX` `BLOCK`)은 `tick.sh`와 스킬이 글자 그대로 읽는다. 바꾸려면 전부 같이 바꾼다.
