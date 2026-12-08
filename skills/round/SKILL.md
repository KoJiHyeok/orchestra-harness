---
name: round
description: 역할 에이전트를 병렬로 돌려 산출물을 만들고 검증하는 한 회차를 진행한다(리서치 → 컨셉 승인 → 작성 → 사실 대조 ∥ 심사 → 방향 결정, 최대 3회차). 서브에이전트 또는 터미널 pane으로 실행한다. "v1 돌리자", "다음 회차", "에이전트 띄워줘", "병렬로 돌려", "pane으로 띄워", "심사 돌려줘", "팩트체크 돌려줘"에 사용.
---

# round — ④ 돌리기

## 0회차: 리서치 → 컨셉 한 장 → ★ 컨셉 승인

1. `researcher`를 두 갈래로 동시에 띄운다. **현장 사실**(문제가 실제로 있나, 얼마나)과 **선행 사례**(이미 누가 했나). 코드라면 기존 구현과 쓸 라이브러리.
   선행 사례 브리프에는 반드시 넣는다: **"이 아이디어를 무너뜨릴 사례 3개를 찾아라."**
2. 결과를 읽고 `${CLAUDE_SKILL_DIR}/templates/concept.md`로 컨셉 한 장을 쓴다(`research/00-concept.md`).
3. **평가 기준을 정한다.** judge가 쓸 평가 항목·배점·합격선이 규칙 문서에 있으면 그 경로를, 없으면 여기서 정해 컨셉 한 장에 적는다. 기준 없이 judge를 돌리면 회차끼리 견줄 수 없다.
4. **사용자에게 승인받는다.** 승인 전에는 `maker`를 띄우지 않는다.

## 한 회차는 이렇게 돈다

```
orchestrator  직전 결과를 읽고 방향을 정해 브리프를 쓴다
     ↓
maker         vN 을 만든다 (맨 아래에 "## 출처 대응" · "## 변경 기록")
     ↓
orchestrator  judge 에게 줄 본문만 잘라 둔다
     ↓
┌ fact-checker ┬ reviewer ┬ judge A ┬ judge B ┐   ← 동시에
     ↓
orchestrator  표로 보고하고, 다음 방향을 정하고, 커밋한다
```

1. **방향을 정해서 넘긴다.** 지적을 그대로 나열해 주지 않는다. 무엇을 반영하고 무엇을 버릴지 정해 브리프의 "정한 것"에 적는다.
2. **judge에게는 본문만 자른 파일을 준다.** maker의 산출물에서 `## 출처 대응` 제목 앞까지를 `reviews/_judge-input_vN.md`로 저장하고(`sed '/^## 출처 대응/,$d'`), judge 브리프는 그 파일만 가리킨다. 원본을 주면 아래의 내부 표까지 읽는다.
3. **judge A와 B는 브리프가 같고 산출 경로만 다르다.** 가능하면 모델을 달리한다.
4. **검증은 매 회차 돌린다.** 고쳐 쓸 때마다 새 주장이 들어온다.
5. **결과는 표로 보고한다.** 회차 · 판정 · 가장 크게 깎인 이유 · 다음에 바꿀 것.
6. 의미 있는 단위마다 **바꾼 파일만** 커밋한다. 회차별 산출물은 지우지 않는다.

## 병렬로 실행하는 두 가지 방법

### 서브에이전트 (기본)

Agent 도구 호출 여러 개를 **한 메시지에** 담으면 동시에 돈다. 프롬프트는 "`briefs/<파일>.md`를 읽고 그대로 실행해라. 끝나면 산출 경로와 세 줄 요약만." 한 줄이면 된다. 역할표의 모델이 에이전트 정의와 다르면 호출의 `model`로 넘긴다.

```
Agent(subagent_type="orchestra-harness:fact-checker", prompt="briefs/fact-checker-v2.md …")
Agent(subagent_type="orchestra-harness:reviewer",     prompt="briefs/reviewer-v2.md …")
Agent(subagent_type="orchestra-harness:judge",        prompt="briefs/judge-a-v2.md …")
Agent(subagent_type="orchestra-harness:judge",        prompt="briefs/judge-b-v2.md …", model=…)
```

### 터미널 pane (선택, herdr 사용자)

길게 도는 작성 작업이나 사용자가 진행을 지켜볼 일에 쓴다.

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/pane.sh" maker   briefs/maker-v1.md sonnet high
bash "${CLAUDE_PLUGIN_ROOT}/scripts/pane.sh" judge.b briefs/judge-b-v1.md
```

- 메인 포함 최대 4칸(2×2). 가득 차면 `FULL`(종료코드 3)이 나온다. 그때는 서브에이전트로 돌린다.
- **띄운 뒤 실제로 시작했는지 본다**: `herdr pane read <id> --lines 40`. 승인 창에서 멈춰 있으면 사용자에게 알린다.
- **기다리기**: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-quiet.sh" <산출 파일> 120`을 Bash 도구의 `run_in_background`로 건다. 조용해졌다는 알림이 오면 pane 화면을 읽어 끝났는지 확인한다. 조용함은 끝남과 다르다.
- **끝난 pane은 바로 닫는다**: `herdr pane close <id>`.
- pane의 권한 모드(`PANE_PERMISSION_MODE`)는 사용자가 정한다. 에이전트가 임의로 올리지 않는다.
- 프로젝트의 `.claude/agents/`를 쓰면 `PANE_AGENT_PREFIX=`를 앞에 붙인다.

herdr가 없으면 pane 방식은 건너뛰고 서브에이전트만 쓴다. 같은 브리프를 읽으므로 지시는 같다.

## 멈추는 규칙

| 상황 | 할 일 |
|---|---|
| 3회차를 마쳤다 | 멈춘다. 마지막 다듬기는 maker가 **필수 수정만** 반영해 `_final`로 낸다. judge는 다시 돌리지 않고, fact-checker와 reviewer만 바뀐 문장에 한 번 더 돌린다 |
| 점수가 1~2점만 올랐다 | 문장 대신 **문제 정의**를 다시 본다. 추가 리서치로 받쳐지는 만큼만 옮긴다. 컨셉 한 장의 "한 문장"이 바뀌면 **다시 승인받는다** |
| 점수가 떨어졌다 | 직전 판으로 돌아가, 바꾼 것 중 무엇 때문인지부터 가린다 |
| 점수가 없는 일이다 | reviewer의 통과/실패와 fact-checker의 ❌ 수로 본다 |
| 조심 표기("(가정)", "확인 범위에서")가 늘었다 | 총량을 정한다. 많으면 확신 없는 글로 읽힌다 |
| 마감 3일 전 | 새 시도를 하지 않는다. 다듬기만 |
| 모델 한도에 걸렸다 | 기다릴지 다른 모델로 채울지 **사용자에게 묻고**, 답을 `CLAUDE.md`에 적는다 |

모의 심사 점수는 절대값이 아니다. **회차 사이의 변화**와 **무엇 때문에 깎였는지**만 본다.

끝나면 `handoff`로 넘어간다.
