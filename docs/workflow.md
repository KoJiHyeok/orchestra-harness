# 흐름 자세히

README의 그림을 **누가 무엇을 정하고, 어떤 파일이 남는지** 중심으로 다시 적는다.

## 전체 흐름

```
세우기 (한 번)
  ① 묻기     규칙 문서를 읽고, 결정만 묻는다 ──────────── ★ 방향 합의
  ② 짜기     PLAN.md · CLAUDE.md · 폴더 뼈대
  ③ 나누기   누가 만들고 누가 검증하나
  ④ 루프     한 바퀴 · 평가 기준 · 큐 · 자율 범위 · 멈춤 ── ★ 구조와 루프 승인

돌기 (계속)
  ⑤ 한 바퀴  READY 하나 → 만들기 → 검증 → 기록 → 기준 갱신 → 다음 작업
             └ 사람에게 가는 것은 LOOP.md에 적은 조건뿐

넘기기 (멈출 때)
  handoff    루프 상태 · 돌고 있는 것 · 끄는 법을 한 장으로
```

승인받는 곳은 세울 때의 ★ 두 곳이고, 둘 다 파일에 적힌다(`context/agreement.md`의 `동의:`, `LOOP.md`의 `승인:`). 루프를 세우는 동안에는 `loop/STOP`이 놓여 있어 승인 전에 돌지 않는다. 그 밖에 세우는 동안 묻는 것은 상위 지침을 뺄지, git, 모델·비용, 권한이다. 도는 동안에는 승인 지점을 따로 두지 않고, 큐의 상태(`PROPOSED`·`BLOCKED`)가 그 역할을 한다.

## 한 바퀴 안에서

| # | 하는 일 | 읽는 것 | 쓰는 것 |
|---|---|---|---|
| 0 | 멈춤 확인, 시작 시각 | `loop/STOP` | — |
| 1 | 읽는다 | `LOOP.md` · `CLAUDE.md`의 역할표 · `loop/rubric.md` · `loop/queue.md` · `loop/log.md` 끝 · `HANDOFF.md` | — |
| 2 | 끊긴 `RUNNING`을 되돌리고, 작업 하나를 고른다 | 큐에서 돌 수 있는 첫 `READY` (의존 작업이 모두 `DONE`) | 큐: `RUNNING` |
| 3 | 만든다 | `LOOP.md`의 종류별 표 | `briefs/<작업>-<역할>.md` → 산출물 (+ 작성 메모) |
| 4 | 검증한다 (만든 쪽과 다른 에이전트) | 산출물 · `loop/rubric.md` | `briefs/<작업>-<검증 역할>.md` → `reviews/<작업>-<역할>.md` 첫 줄 `VERDICT` |
| 5 | 기록한다 | — | `loop/log.md`에 한 줄 덧붙임 · 큐의 상태와 `note:` `blocked:` · `context/decisions.md` |
| 6 | 평가 기준을 갱신한다 | 검증 결과의 "기준에 더할 것" | `loop/rubric.md` 버전 올림 |
| 7 | 다음 작업을 올린다 | 결과 | 큐: `READY`(스스로 이어 가도 되는 것만) 또는 `PROPOSED` |
| 8 | 보고를 덮어쓴다 | — | `loop/REPORT.md` |
| 9 | 커밋한다 | — | 허용 경로 안에서 이번 바퀴에 바꾼 파일만 |

판정은 셋이다.

| 판정 | 뜻 | 처리 |
|---|---|---|
| `PASS` | 기준을 모두 지켰다 | `DONE` |
| `FIX` | 고치면 되는 위반이 있다 | 한 번만 고치고 검증자 전원이 다시 본다(브리프와 결과는 `-r2`로 새로 쓴다). 또 `FIX`면 `BLOCKED` |
| `BLOCK` | 고쳐서 될 일이 아니다 | 고치지 않는다. `BLOCKED`로 두고 필요한 결정을 적는다. `FIX`와 섞여 있어도 `BLOCK`이다 |

`VERDICT` 줄이 없거나 결과 파일이 없으면 `BLOCK`으로 친다. `judge`의 점수는 판정에 넣지 않는다. `BLOCK`으로 끝난 바퀴는 push하지 않는다.

## 큐의 상태

```mermaid
stateDiagram-v2
    [*] --> PROPOSED: 루프나 사람이 제안
    [*] --> READY: 자율 범위 안의 작업
    PROPOSED --> READY: 사람이 승인
    PROPOSED --> DROPPED: 사람이 버림
    READY --> RUNNING: lap이 고름
    RUNNING --> DONE: PASS
    RUNNING --> BLOCKED: BLOCK 또는 FIX 두 번
    RUNNING --> READY: 끊긴 바퀴를 되돌림
    BLOCKED --> READY: 사람이 풀어 줌
    BLOCKED --> DROPPED: 사람이 버림
    READY --> DROPPED: 사람이 버림
```

사람이 `PROPOSED`를 `READY`로 고쳐 적는 것이 승인이다. 따로 승인 절차를 만들지 않는다. 사용자만 할 수 있는 일(제출·공개 등)이 필요한 작업은 루프가 준비까지만 하고 `BLOCKED`로 둔다.

루프가 서는 것은 둘뿐이다: `loop/STOP`이 있을 때, 돌 수 있는 `READY`가 없을 때. `BLOCKED`가 생겨도 다른 `READY`가 있으면 계속 돌고, 사람이 볼 것은 `loop/REPORT.md` 맨 위에 올라간다.

## 누가 정하나

| 등급 | 예 | 처리 |
|---|---|---|
| 자동 | 허용 경로 안의 문서·코드·리서치, 로컬 실행과 측정, 검증, 커밋, 다음 작업 제안 | 묻지 않고 한다 |
| 자동(상한) | 돈이나 한도를 쓰는 실행 | 정한 상한 안에서만. 넘으면 `BLOCKED` |
| 사람 승인 | 방향 변경, 기준을 낮추는 변경, 새 외부 자원, 예산 상향 | `PROPOSED`로 올리고 멈춘다 |
| 사용자만 | 제출·공개·배포·결제·삭제 | 준비까지만 한다 |

이 표는 프로젝트마다 `LOOP.md`에 다시 적는다. 그 밖에 사용자가 직접 정하는 것:

| 사용자가 정한다 | orchestrator가 제안한다 |
|---|---|
| 방향 (범위·주제) | 방향 추천: 자격 요건과 다른 작업과의 겹침부터 걸러서 |
| 역할 배치, 모델과 비용 | 역할표, 어떤 역할에 어떤 급의 모델이 맞는지 |
| 한도에 걸렸을 때 기다릴지 대체할지 | 대체안 |
| pane과 예약 실행의 권한 모드 | 권한 때문에 멈춘 지점의 보고 |
| 루프를 언제 예약으로 올릴지 | 손으로 돈 바퀴의 기록 |

## 단계마다 남는 파일

| 단계 | 파일 | 누가 쓰나 |
|---|---|---|
| ① 묻기 | `context/agreement.md` | orchestrator |
| ② 짜기 | `PLAN.md` · `CLAUDE.md` · 폴더 뼈대 | orchestrator |
| ③ 나누기 | `CLAUDE.md`의 `## 역할` | orchestrator |
| ④ 루프 세우기 | `LOOP.md` · `loop/rubric.md` · `loop/queue.md` · `loop/log.md` · `loop/REPORT.md` · `.gitignore` | orchestrator |
| ⑤ 한 바퀴 | `briefs/<작업>-<역할>.md` | orchestrator |
| | `research/<작업>-<주제>.md` | researcher |
| | 산출물(`draft/…`, `src/…`) + `<이름>.notes.md` | maker |
| | `reviews/<작업>-<역할>.md` | fact-checker · reviewer · judge |
| | `loop/log.md` · `loop/queue.md` · `loop/REPORT.md` · `context/decisions.md` | orchestrator |
| 넘기기 | `HANDOFF.md` · (있으면) `out/` | orchestrator |

산출물 경로가 역할마다 겹치지 않는다. 그래서 동시에 돌려도 서로의 파일을 덮어쓰지 않는다.

maker의 작성 메모(`*.notes.md`)에는 출처 대응과 변경 기록이 들어간다. 산출물 안에 넣지 않는 이유는 둘이다. 형식·분량 기준을 깨고, 평가자에게 내부 자료가 딸려 간다.

## 종류에 따라 바뀌는 것

역할의 이름은 그대로 두고 하는 일을 바꾼다.

| | 문서 (제안서·보고서) | 코드·제품 | 데이터·모델 | 계속 도는 자동화 |
|---|---|---|---|---|
| `researcher` | 현장 사실, 선행 사례 | 기존 구현, 라이브러리, 이슈 | 비슷한 문제의 해법, 데이터 특성 | 바깥의 변화(새 공지, 새 입력) |
| `maker` | 원고 | 구현 + 테스트 | 실험 코드, 파이프라인 | 이번 주기의 결과물 |
| `fact-checker` | 문장 ↔ 원문 대조 | 테스트를 직접 실행해 대조 | 점수 재현, 누수 점검 | 결과 ↔ 입력 대조 |
| `reviewer` | 분량·형식·규정 | 코드 리뷰, 요구사항 대조 | 제출 형식, 규칙 | 형식, 빠진 것 |
| `judge` (선택) | 심사위원·담당자·이용자 | README와 실행 기록만 보고 평가 | 보통 쓰지 않는다 (점수가 평가다) | 받아 보는 사람의 눈 |
| 한 바퀴 | 한 절, 또는 한 번 고쳐 쓰기 | 기능 하나 | 실험 하나 | 한 주기 |
| 평가 기준의 예 | 분량 이내 · 문장마다 출처 | 테스트 통과 · 응답 시간 | 사전 문턱 · 누수 없음 | 빠진 입력 없음 · 형식 |

## 브리프가 일을 넘기는 단위다

에이전트는 orchestrator의 대화를 보지 못한다. **브리프에 없는 것은 모른다.** 그래서 일은 말이 아니라 파일로 넘긴다.

- 지시를 나중에 다시 볼 수 있다. 무엇을 시켰는지가 `briefs/`에 그대로 남는다.
- 같은 브리프로 다른 모델에게 다시 시킬 수 있다.
- 서브에이전트든 pane이든 같은 파일을 읽는다. 실행 방식을 바꿔도 지시는 그대로다.

양식은 `skills/roles/templates/brief.md`. 가장 중요한 칸은 **"정한 것"**이다. 지적 열 개를 그대로 넘기면 maker는 열 개를 다 조금씩 반영한다. 무엇을 반영하고 무엇을 버릴지 orchestrator가 정해서 넘긴다.

## 세션 밖에서 돌리기 (`tick.sh`)

```bash
bash loop/tick.sh <프로젝트 폴더>
```

`loop` 스킬이 플러그인의 `scripts/tick.sh`를 프로젝트의 `loop/tick.sh`로 복사해 둔다. 플러그인 폴더의 경로는 업데이트 때 바뀔 수 있어서, 예약에는 프로젝트 안의 경로를 쓴다. 한 번 부르면 한 바퀴다. 주기는 cron이나 launchd가 만든다.

| 순서 | 확인 | 아니면 |
|---|---|---|
| ① | `loop/STOP`이 없다 | 아무것도 하지 않는다 |
| ② | 지금이 `TICK_HOURS` 안이다 | 아무것도 하지 않는다. 형식이 틀리면 오류로 끝난다 |
| ③ | 돌 수 있는 `READY`가 있다, 또는 끊긴 `RUNNING`이 남아 있다 | 에이전트를 부르지 않는다 |
| ④ | 오늘 돈 바퀴가 `TICK_MAX_LAPS`보다 적다 | 아무것도 하지 않는다 |
| ⑤ | 다른 tick이 돌고 있지 않다 (`loop/.lock`) | 겹쳐 돌지 않는다. 죽었거나 시간 제한보다 오래된 잠금은 넘겨받는다 |
| ⑥ | `claude -p "/orchestra-harness:lap"` 실행 | 출력은 `loop/runs/`. `TICK_MAX_MINUTES`를 넘기면 끊는다 |

| 환경변수 | 뜻 | 기본값 |
|---|---|---|
| `TICK_HOURS` | 도는 시간대 `시작-끝` (끝 시각은 포함하지 않음). 예: `23-08` | 항상 |
| `TICK_MAX_MINUTES` | 한 바퀴의 시간 제한(분) | 90 |
| `TICK_MAX_LAPS` | 하루에 돌 바퀴 수의 상한 | 없음 |
| `TICK_CLAUDE_ARGS` | `claude`에 더 넘길 인자. 공백이 든 인자는 넘기지 못한다 | — |
| `TICK_PROMPT` | 실행할 프롬프트 | `/orchestra-harness:lap` |
| `TICK_DRY_RUN=1` | 무엇을 할지만 출력 | — |

| 종료코드 | 뜻 |
|---|---|
| 0 | 돌았거나 돌 일이 없었다 |
| 2 | 사용법·환경 오류 (폴더 없음, 형식이 틀린 값, `claude`를 찾지 못함) |
| 3 | `claude`는 끝났는데 `loop/log.md`가 늘지 않았다. 바퀴가 돌지 않은 것이다 |
| 그 밖 | `claude`의 종료코드. 시간 제한으로 끊기면 143 |

- **권한.** 예약 실행은 사람 없이 돈다. 권한이 미리 열려 있지 않으면 쓰기와 커밋이 거부된 채 바퀴가 끝나고, `tick.sh`는 종료코드 3으로 알린다. 어디까지 열지는 사용자가 정해 프로젝트의 `.claude/settings.json`에 적는다. 권한을 닫은 상태로는 돌려 보지 않았다.
- **PATH.** cron의 PATH에는 보통 `claude`가 없다. 예약 줄에 PATH를 적는다(README의 예시).
- **git에 넣지 않는 것.** `loop/runs/`, `loop/.lock/`, `loop/tick.log`는 `loop` 스킬이 세울 때 `.gitignore`에 넣는다.
- **같은 폴더에서 사람도 일한다면** 루프 전용 작업 폴더(git worktree)와 브랜치를 따로 두는 편이 안전하다. 루프의 커밋과 사람의 커밋이 섞이지 않는다.
- **끄기.** `loop/STOP`을 만들고 안에 이유를 한 줄 적는다. 다시 돌리려면 파일을 지운다. 예약 자체를 없애려면 cron·launchd 항목을 지운다.
- 확인한 것은 macOS의 bash 3.2와 BSD 도구에서다. Linux에서는 돌려 보지 않았다.

## pane 운용 (herdr)

스크립트는 플러그인 폴더 안에 있다. `lap` 스킬이 `${CLAUDE_PLUGIN_ROOT}/scripts/pane.sh`로 부른다.

```bash
bash <플러그인 폴더>/scripts/pane.sh <role> <brief.md> [model] [effort]
```

- 메인 포함 **최대 4칸**(2×2). 차면 `FULL`(종료코드 3) → 서브에이전트로 돌린다.
- 같은 에이전트를 여러 개 띄울 때는 `judge.b`처럼 `.` 뒤에 구분자를 붙인다.
- 띄운 뒤 30초쯤에 `herdr pane read <id> --lines 40`으로 실제로 시작했는지 본다.
- 기다릴 때는 `scripts/wait-quiet.sh <산출 파일> 120`을 백그라운드로 건다. 파일이 120초 동안 안 바뀌면 알림이 온다. 조용함은 끝남과 다르므로(승인 창에서 멈춰도 조용하다) pane 화면을 읽어 확인한 뒤에 닫는다.
- **끝난 pane은 바로 닫는다.** 칸을 막고 화면을 어지럽힌다.
- 칸이 모자라면 역할을 합친다. 사실 대조와 규정 점검을 한 에이전트에 맡겨도 된다.

| 환경변수 | 뜻 | 기본값 |
|---|---|---|
| `PANE_ROOT` | 프로젝트 폴더 | 현재 폴더 |
| `PANE_AGENT_PREFIX` | 에이전트 이름 앞에 붙일 것 | `orchestra-harness:` |
| `PANE_ENGINE` | `claude` 또는 `codex` | `claude` |
| `PANE_PERMISSION_MODE` | pane의 권한 모드 | 지정하지 않음 |
| `PANE_CLAUDE_ARGS` | `claude`에 더 넘길 인자 | — |
| `PANE_CODEX_NETWORK=1` | codex 샌드박스에서 네트워크를 연다 | 닫음 |
| `PANE_DRY_RUN=1` | 실행할 명령만 출력 | — |

codex 엔진에서는 에이전트 정의의 본문을 브리프 앞에 붙여 넘긴다. 이때 브리프 옆에 `<brief>.prompt.txt`와 `<brief>.last.md`가 생기므로 프로젝트의 `.gitignore`에 넣어 둔다. codex 엔진은 이 리포에서 실제로 돌려 확인하지 않았다.

## 다른 계열 모델 검증자 (agy)

pane 없이 돈다. 오래 걸려도 지켜볼 것이 없는 검증·심사에 쓴다.

```bash
bash <플러그인 폴더>/scripts/cross-review.sh <role> <brief.md> <reviews/...md> [model] [effort]
```

- 기본 모델 `gemini-4-neon`, 기본 `--mode plan`(읽기 전용). 모델은 파일을 쓰지 않고, 마지막 응답을 스크립트가 산출 경로에 쓴다. 산출 경로가 이미 있으면 덮어쓰지 않는다.
- 역할 정의는 프로젝트의 `.claude/agents/<role>.md`를 먼저, 없으면 플러그인의 `agents/`를 찾는다. `judge-b`·`judge.b`는 `judge`로 찾는다.
- 종료코드: 0 성공 · 1 사용법 · 2 모델 호출 실패 → 같은 브리프로 서브에이전트.

| 환경변수 | 뜻 | 기본값 |
|---|---|---|
| `CROSS_ROOT` | 프로젝트 폴더 | 현재 폴더 |
| `CROSS_MODEL` | 모델 | `gemini-4-neon` |
| `CROSS_MODE` | `agy --mode` | `plan` |
| `CROSS_TIMEOUT` | `agy --print-timeout` | `20m` |
| `CROSS_DRY_RUN=1` | 넘길 프롬프트만 출력 | — |

만드는 역할에 쓰지 않는 이유: 사고 수준이 높으면 첫 응답까지 오래 걸리고 도는 동안 진행이 보이지 않는다. 반대로 결과만 받으면 되는 대조·심사에는 이 단점이 문제가 되지 않는다.
