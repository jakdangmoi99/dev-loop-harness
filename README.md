# 🔄 dev-loop-harness

**Claude Code용 자동 개발 루프 스크립트** — Anthropic의 [Harness Design for Long-Running Apps](https://www.anthropic.com/engineering/harness-design-long-running-apps) 패턴 기반

AI가 기획 → 구현 → 검증 → 수정을 **자동으로 반복**하면서 코드를 완성합니다.
사용자는 처음에 요구사항만 입력하면 나머지는 전자동.

## 스크립트 2종

| 스크립트 | 용도 | 사용 시점 |
|----------|------|-----------|
| `dev-loop.sh` | 새 프로젝트 생성 | "0에서 만들기" |
| `improve-loop.sh` | 기존 프로젝트 개선 | "1에서 더 좋게" |

## 사전 준비

- [Claude Code](https://claude.ai/code) 설치 (터미널에서 `claude` 명령 가능해야 함)
- 실행 권한 부여: `chmod +x dev-loop.sh improve-loop.sh`

## 사용법

### 새 프로젝트 만들기
```bash
./dev-loop.sh "쿠팡 골드박스 상품을 크롤링하는 Python 스크립트"
```

### 기존 프로젝트 개선하기
```bash
./improve-loop.sh ./my-project "크롤링 속도 개선하고 대시보드 UI 바꿔줘"
```

## 작동 방식

### dev-loop.sh (새 프로젝트)
```
Phase 0: 요구사항 인터뷰 (사용자 입력 — 여기만!)
  ↓
Phase 1: 기획 (기능명세서 자동 생성)
  ↓
Phase 2: 구현 (스프린트 단위 코드 작성)
  ↓
Phase 3: 검증 (QA 에이전트가 실행 + 테스트)
  ↓  ↑ 버그 있으면 자동 수정 (최대 7회)
  ↓  ↑ 같은 버그 3회 반복 → Phase 1로 재기획
  ↓
Phase 4: 코드 개선 (리팩토링 + README 생성)
```

### improve-loop.sh (기존 프로젝트)
```
원본 프로젝트 복사 (원본 절대 안 건드림)
  ↓
Phase 0: 개선 목적 인터뷰 (사용자 입력 — 여기만!)
  ↓
Phase 1: 코드 분석 + 개선 계획
  ↓
Phase 2: 개선 구현
  ↓
Phase 3: 검증 → 버그 있으면 자동 수정 (최대 7회)
  ↓
Phase 4: 원본 vs 개선본 비교 리포트
```

## 설정 (스크립트 상단)

| 변수 | 기본값 | 설명 |
|------|--------|------|
| `MAX_FIX_LOOPS` | 7 | 검증→수정 최대 반복 횟수 |
| `MAX_REPLAN` | 2 | 재기획 최대 횟수 |
| `STUCK_THRESHOLD` | 3 | 같은 버그 반복 시 재기획 트리거 |
| `MODEL` | opus | 사용할 Claude 모델 |

## 산출물

실행 후 `docs/` (또는 `docs_improvement/`) 폴더에 모든 기록이 저장됩니다:

- `requirements.md` — 상세 요구사항서
- `plan.md` — 기능명세서
- `implementation.md` — 구현 기록
- `eval_round_*.md` — 검증 결과
- `fix_round_*.md` — 수정 기록
- `improvements.md` — 개선 기록
- `comparison_report.md` — 원본 vs 개선본 비교 (improve-loop만)

## 참고

- [Harness Design for Long-Running Apps](https://www.anthropic.com/engineering/harness-design-long-running-apps) — 이 스크립트의 이론적 배경
- GAN에서 영감을 받은 Generator-Evaluator 패턴 적용
- 모델이 좋아질수록 반복 횟수가 줄어드는 구조
