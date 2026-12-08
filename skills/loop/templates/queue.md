# 루프 작업 큐

> `lap`은 위에서부터 돌 수 있는 첫 `READY`(`deps`의 작업이 모두 `DONE`) 하나를 실행한다.
> 상태: `PROPOSED`(사람 승인 전) → `READY` → `RUNNING` → `DONE` | `BLOCKED` | `DROPPED`
> 형식: `## T-번호 | 상태 | 종류 | 갱신 시각` 다음 줄부터 `키: 값`. 상태 칸에는 상태 이름만 쓴다.
> 종류 = research · design · make · experiment · review
> 키 = title · brief · done · deps · note(결과, 되돌린 이유) · blocked(사유와 필요한 결정)
> 사람: `PROPOSED`를 `READY`로 바꾸면 승인이다. `BLOCKED`는 `blocked:`를 보고 `READY`나 `DROPPED`로 바꾼다.

## T-001 | READY | research | <YYYY-MM-DD HH:MM>
title: <한 줄>
brief: <무엇을 근거로 무엇을 만드나. 읽을 파일과 산출 경로>
done: <끝났다고 볼 조건. 확인할 수 있게>
deps: —

## T-002 | READY | design | <YYYY-MM-DD HH:MM>
title: <컨셉 한 장 — context/concept.md>
brief: <…>
done: <…>
deps: T-001

## T-003 | PROPOSED | make | <YYYY-MM-DD HH:MM>
title: <컨셉에 의존하는 첫 만들기. 사람이 컨셉을 읽고 READY로 바꾸면 승인이다>
brief: <…>
done: <…>
deps: T-002
