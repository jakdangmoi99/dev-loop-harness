#!/bin/bash
# ============================================================
# ✨ improve-loop.sh — 기존 웹앱 자동 개선 루프 (Harness Pattern)
#
# 사용법:
#   chmod +x improve-loop.sh
#   ./improve-loop.sh ./PA-Briefing-Center "크롤링 속도 개선하고 대시보드 UI 바꿔줘"
#
# 작동 방식:
#   1. 원본 프로젝트를 복사 (원본 절대 안 건드림)
#   2. Phase 0: 개선 목적 인터뷰 (사용자 입력 — 여기만!)
#   3. Phase 1: 현재 코드 분석 + 개선 계획
#   4. Phase 2: 개선 구현
#   5. Phase 3: 검증 → 버그 있으면 Phase 2로 (최대 7회)
#              → 같은 버그 3회 반복되면 Phase 1로 (재설계)
#   6. Phase 4: 원본 vs 개선본 비교 리포트
#   → 완료
#
# 사용자가 개입하는 구간: Phase 0뿐. 나머지는 전자동.
# ============================================================

set -e

# ---- 설정 ----
MAX_FIX_LOOPS=7
MAX_REPLAN=2
STUCK_THRESHOLD=3
MAX_EVOLUTION=5          # ⭐ 품질 진화 최대 반복 횟수
QUALITY_THRESHOLD=8      # ⭐ 이 점수 이상이면 진화 루프 종료 (10점 만점)
MODEL="opus"
SKIP_PERMS="--dangerously-skip-permissions"

# ---- 색상 ----
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# ---- 입력 확인 ----
if [ -z "$1" ] || [ -z "$2" ]; then
    echo -e "${RED}❌ 사용법: ./improve-loop.sh [원본 프로젝트 경로] \"개선하고 싶은 점\"${NC}"
    echo ""
    echo "예시:"
    echo "  ./improve-loop.sh ./PA-Briefing-Center \"크롤링 속도 개선하고 에러 처리 보강\""
    echo "  ./improve-loop.sh ./my-web-app \"모바일 반응형 추가하고 로딩 속도 개선\""
    echo "  ./improve-loop.sh ~/projects/dashboard \"차트 디자인 개선하고 다크모드 추가\""
    exit 1
fi

ORIGINAL_DIR="$(cd "$1" && pwd)"
IMPROVEMENT_GOAL="$2"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
PROJECT_NAME=$(basename "$ORIGINAL_DIR")
IMPROVED_DIR="${ORIGINAL_DIR}_improved_${TIMESTAMP}"
DOCS_DIR="$IMPROVED_DIR/docs_improvement"
REPLAN_COUNT=0

# ---- 원본 복사 ----
echo ""
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  ✨ 기존 웹앱 자동 개선 루프               ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
echo ""
echo -e "원본:   ${CYAN}$ORIGINAL_DIR${NC}"
echo -e "목표:   ${GREEN}$IMPROVEMENT_GOAL${NC}"
echo -e "모델:   ${CYAN}$MODEL${NC} | 최대 수정: ${CYAN}${MAX_FIX_LOOPS}회${NC}"
echo ""

echo -e "${YELLOW}📦 원본 프로젝트 복사 중...${NC}"

# node_modules, .git, __pycache__ 등 불필요한 파일 제외하고 복사
rsync -a \
    --exclude='node_modules' \
    --exclude='.git' \
    --exclude='__pycache__' \
    --exclude='.next' \
    --exclude='dist' \
    --exclude='build' \
    --exclude='.env' \
    --exclude='*.pyc' \
    "$ORIGINAL_DIR/" "$IMPROVED_DIR/"

mkdir -p "$DOCS_DIR"

echo -e "${GREEN}✅ 복사 완료 → $IMPROVED_DIR${NC}"
echo -e "${GREEN}   (원본은 절대 건드리지 않습니다)${NC}"
echo ""

# ============================================================
# Phase 0: 개선 목적 인터뷰
# ============================================================
echo -e "${CYAN}💬 Phase 0: 개선 목적 정리 중...${NC}"
echo -e "${CYAN}   (이 단계에서만 입력이 필요합니다. 이후는 전자동!)${NC}"
echo ""

# 먼저 프로젝트 구조 파악
PROJECT_STRUCTURE=$(find "$IMPROVED_DIR" -type f \
    ! -path "*/node_modules/*" \
    ! -path "*/.git/*" \
    ! -path "*/__pycache__/*" \
    ! -path "*/docs_improvement/*" \
    | head -50 \
    | sed "s|$IMPROVED_DIR/||g")

# Claude가 프로젝트를 분석하고 맞춤 질문 생성
QUESTIONS=$(claude -p "사용자가 기존 웹앱 프로젝트를 개선하려고 합니다.

프로젝트 이름: $PROJECT_NAME
개선 요청: \"$IMPROVEMENT_GOAL\"

프로젝트 파일 구조:
$PROJECT_STRUCTURE

이 프로젝트와 개선 요청을 보고, 정확한 개선 방향을 잡기 위한 핵심 질문 5개를 만드세요.
각 질문에는 번호가 있는 선택지 3~4개를 제공하세요.

질문은 다음을 포함해야 합니다:
- 개선의 우선순위 (성능 vs 디자인 vs 기능 vs 안정성)
- 개선 범위 (특정 부분만 vs 전체)
- 기존 기능 보존 수준 (완전 보존 vs 일부 변경 허용)
- 기술적 제약 (호환성, 배포 환경 등)

포맷:
Q1. [질문]
  1) [선택지1]
  2) [선택지2]
  3) [선택지3]

Q2. ...

마지막에 이 안내를 추가하세요:
💡 각 질문에 번호로 답해주세요. 추가 설명이 있으면 자유롭게 적어도 됩니다.
   예시: 1, 3, 2, 1, 자유입력
" \
  --model "$MODEL" \
  $SKIP_PERMS \
  --output-format text)

echo "$QUESTIONS"
echo ""
echo -e "${YELLOW}──────────────────────────────────────────${NC}"
echo -ne "${GREEN}▶ 답변 입력: ${NC}"
read -r USER_ANSWERS

# 상세 개선 요구사항서 생성
DETAILED_GOAL=$(claude -p "사용자의 기존 웹앱 개선 요청입니다.

프로젝트: $PROJECT_NAME
원래 요청: \"$IMPROVEMENT_GOAL\"

질문과 답변:
$QUESTIONS

사용자 답변: $USER_ANSWERS

프로젝트 파일 구조:
$PROJECT_STRUCTURE

위 정보를 종합하여 개선 요구사항서를 작성하세요.

# 개선 요구사항서
## 현재 상태 요약
[프로젝트 구조로 추측되는 현재 상태]

## 개선 목표
[무엇을 어떻게 개선할지 2~3문장]

## 개선 항목 (우선순위 순)
1. [항목]: [상세 설명] — 우선순위: 높음/중간/낮음
2. ...

## 보존해야 할 것 (절대 건드리면 안 되는)
- [기존 기능/데이터/구조 중 보존할 것]

## 기술적 제약
- [주의할 점들]

## 성공 기준
- [이것이 되면 개선 완료라고 판단할 수 있는 기준]
" \
  --model "$MODEL" \
  $SKIP_PERMS \
  --output-format text)

echo "$DETAILED_GOAL" > "$DOCS_DIR/improvement_requirements.md"
echo ""
echo -e "${GREEN}✅ 개선 요구사항 정리 완료 → docs_improvement/improvement_requirements.md${NC}"
echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}  🚀 이제부터 전자동입니다. 완료될 때까지 기다려주세요!${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# ============================================================
# Phase 1: 코드 분석 + 개선 계획
# ============================================================
run_analysis_and_planning() {
    local REPLAN_REASON="$1"

    if [ -z "$REPLAN_REASON" ]; then
        echo -e "${YELLOW}🔬 Phase 1: 코드 분석 + 개선 계획 수립 중...${NC}"
    else
        echo -e "${YELLOW}🔬 Phase 1: 재분석 + 재설계 중... (사유: 반복 실패)${NC}"
    fi

    REQUIREMENTS=$(cat "$DOCS_DIR/improvement_requirements.md")

    local REPLAN_CONTEXT=""
    if [ -n "$REPLAN_REASON" ]; then
        REPLAN_CONTEXT="

⚠️ 이전 개선 계획으로 구현했으나 다음 문제가 반복 발생했습니다:
$REPLAN_REASON

이전 접근법의 문제점을 분석하고, 완전히 다른 방법을 시도하세요.
이전 계획: $(cat "$DOCS_DIR/improvement_plan.md" 2>/dev/null || echo '없음')"
    fi

    claude -p "당신은 시니어 소프트웨어 아키텍트입니다.

기존 웹앱 프로젝트를 개선해야 합니다.
프로젝트 위치: $IMPROVED_DIR

=== 개선 요구사항 ===
$REQUIREMENTS
=== 끝 ===$REPLAN_CONTEXT

다음 순서로 작업하세요:

1단계: 프로젝트의 모든 주요 파일을 읽고 현재 구조를 완전히 파악
2단계: 코드 품질, 아키텍처, 성능, UX 관점에서 현재 상태를 분석
3단계: 개선 계획을 수립

코드는 절대 수정하지 마세요. 분석과 계획만 합니다.

다음 포맷으로 출력하세요:

# 코드 분석 및 개선 계획

## 현재 상태 분석
### 아키텍처
[현재 코드 구조, 사용된 기술, 패턴 분석]

### 잘된 점
[유지해야 할 좋은 부분]

### 문제점
1. [문제]: [설명] — 심각도: 높음/중간/낮음
2. ...

## 개선 계획 (구현 순서대로)
### Step 1: [제목]
- 변경 대상 파일: [파일 목록]
- 변경 내용: [구체적 설명]
- 예상 효과: [개선 효과]
- 리스크: [주의할 점]

### Step 2: ...

## 절대 건드리면 안 되는 것
- [보존할 파일/기능/데이터]

## 예상 개선 효과 요약
[before → after 비교]
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text \
      > "$DOCS_DIR/improvement_plan.md"

    echo -e "${GREEN}✅ 분석 및 계획 완료 → docs_improvement/improvement_plan.md${NC}"
    echo ""
}

run_analysis_and_planning ""

# ============================================================
# Phase 2: 개선 구현
# ============================================================
run_improvement() {
    echo -e "${YELLOW}🔨 Phase 2: 개선 구현 중...${NC}"

    PLAN_CONTENT=$(cat "$DOCS_DIR/improvement_plan.md")

    local PREV_FIXES=""
    for f in "$DOCS_DIR"/fix_round_*.md; do
        [ -f "$f" ] && PREV_FIXES="$PREV_FIXES
$(cat "$f")"
    done

    local FIX_CONTEXT=""
    if [ -n "$PREV_FIXES" ]; then
        FIX_CONTEXT="

=== 이전 수정 기록 (같은 실수를 반복하지 마세요) ===
$PREV_FIXES
=== 끝 ==="
    fi

    claude -p "당신은 시니어 개발자입니다.

기존 웹앱 프로젝트를 개선해야 합니다.
프로젝트 위치: $IMPROVED_DIR

=== 개선 계획 ===
$PLAN_CONTENT
=== 끝 ===$FIX_CONTEXT

구현 규칙:
1. 개선 계획의 Step 순서대로 하나씩 구현
2. 각 Step 완료 후 해당 기능이 정상 동작하는지 확인
3. '절대 건드리면 안 되는 것'은 절대 수정하지 마세요
4. 기존 기능이 깨지지 않도록 최대한 주의
5. 새로운 패키지를 추가했다면 requirements.txt 또는 package.json 업데이트
6. 구현이 끝나면 실제로 실행해서 동작 확인

구현 완료 후 다음 내용을 출력하세요:
- 수정한 파일 목록과 변경 내용 요약
- 새로 추가한 파일
- 삭제한 파일 (있으면)
- 실행 방법 (변경된 경우)
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text \
      > "$DOCS_DIR/implementation.md"

    echo -e "${GREEN}✅ 개선 구현 완료 → docs_improvement/implementation.md${NC}"
    echo ""
}

run_improvement

# ============================================================
# Phase 3 ↔ Phase 2 루프 (+ 재설계 루프)
# ============================================================
FIX_COUNT=0
HAS_BUGS=true
PREV_BUG_SUMMARY=""
SAME_BUG_COUNT=0

while [ "$HAS_BUGS" = true ] && [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; do
    FIX_COUNT=$((FIX_COUNT + 1))

    echo -e "${YELLOW}🔍 Phase 3: 검증 중... (${FIX_COUNT}/${MAX_FIX_LOOPS}회차)${NC}"

    REQUIREMENTS=$(cat "$DOCS_DIR/improvement_requirements.md")

    EVAL_RESULT=$(claude -p "당신은 회의적인 QA 엔지니어입니다.
남이 만든 코드를 리뷰하는 마음으로 냉정하게 평가하세요.

프로젝트 위치: $IMPROVED_DIR

이 프로젝트는 기존 웹앱을 개선한 것입니다. 다음을 검증하세요:

=== 개선 요구사항 ===
$REQUIREMENTS
=== 끝 ===

검증 항목:
1. 프로젝트의 모든 주요 파일을 읽고 구조 파악
2. 필요한 패키지 설치 후 실제 실행
3. 개선 요구사항에 명시된 항목들이 실제로 반영되었는지 확인
4. 기존 기능이 깨지지 않았는지 확인 (이게 제일 중요!)
5. 새로 추가된 기능이 정상 동작하는지 확인
6. 엣지 케이스 테스트

중요: '아마 잘 될 것이다'는 금지. 반드시 직접 실행하고 확인하세요.

결과를 다음 포맷으로 출력하세요:

# 검증 결과

## 실행 결과: 성공 / 실패

## 개선 항목 반영 확인
- [항목1]: ✅ 반영됨 / ❌ 미반영 / ⚠️ 부분 반영
- [항목2]: ...

## 기존 기능 보존 확인
- [기능1]: ✅ 정상 / ❌ 깨짐
- [기능2]: ...

## 발견된 버그
### Bug #1: [제목]
- 증상: [정확한 에러 메시지]
- 원인: [분석]
- 심각도: 치명적 / 높음 / 중간 / 낮음
- 수정방안: [구체적 방법]
- 구조적문제여부: YES / NO

(버그가 없으면 '없음')

## 종합 판정: PASS / FAIL
## 버그 요약 키워드: [핵심 키워드 나열]
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text)

    echo "$EVAL_RESULT" > "$DOCS_DIR/eval_round_${FIX_COUNT}.md"
    echo -e "${GREEN}✅ 검증 완료 → docs_improvement/eval_round_${FIX_COUNT}.md${NC}"

    if echo "$EVAL_RESULT" | grep -qi "종합 판정.*PASS"; then
        HAS_BUGS=false
        echo -e "${GREEN}🎉 검증 통과!${NC}"
    else
        echo -e "${RED}🐛 버그 발견 (${FIX_COUNT}/${MAX_FIX_LOOPS})${NC}"

        # 같은 버그 반복 감지
        CURRENT_BUG_SUMMARY=$(echo "$EVAL_RESULT" | grep -i "버그 요약 키워드" || echo "")

        if [ -n "$PREV_BUG_SUMMARY" ] && [ "$CURRENT_BUG_SUMMARY" = "$PREV_BUG_SUMMARY" ]; then
            SAME_BUG_COUNT=$((SAME_BUG_COUNT + 1))
            echo -e "${RED}   ⚠️ 같은 버그 ${SAME_BUG_COUNT}회 반복 감지${NC}"
        else
            SAME_BUG_COUNT=1
        fi
        PREV_BUG_SUMMARY="$CURRENT_BUG_SUMMARY"

        # 재설계 필요 판단
        NEEDS_REPLAN=false

        if echo "$EVAL_RESULT" | grep -qi "구조적문제여부.*YES"; then
            NEEDS_REPLAN=true
            echo -e "${RED}   🏗️ 구조적 문제 감지 → 재설계 필요${NC}"
        fi

        if [ $SAME_BUG_COUNT -ge $STUCK_THRESHOLD ]; then
            NEEDS_REPLAN=true
            echo -e "${RED}   🔄 같은 버그 ${STUCK_THRESHOLD}회 반복 → 재설계 필요${NC}"
        fi

        if [ "$NEEDS_REPLAN" = true ] && [ $REPLAN_COUNT -lt $MAX_REPLAN ]; then
            REPLAN_COUNT=$((REPLAN_COUNT + 1))
            echo -e "${YELLOW}   📋 재설계 시작 (${REPLAN_COUNT}/${MAX_REPLAN})${NC}"

            run_analysis_and_planning "$EVAL_RESULT"
            run_improvement
            SAME_BUG_COUNT=0
            PREV_BUG_SUMMARY=""

        elif [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; then
            echo -e "${YELLOW}   🔧 수정 중...${NC}"

            claude -p "다음 검증 결과에서 발견된 버그들을 수정하세요.
프로젝트 위치: $IMPROVED_DIR

=== 검증 결과 ===
$EVAL_RESULT
=== 끝 ===

수정 규칙:
1. 심각도가 높은 버그부터 순서대로 수정
2. 기존 기능이 깨진 경우 이것을 최우선으로 복구
3. 수정할 때 다른 기능을 건드리지 않도록 주의
4. 수정 후 해당 부분이 동작하는지 직접 실행해서 확인
5. 이전에 같은 버그를 고쳤다면 다른 접근법을 시도

수정한 내용을 정리해서 출력하세요.
" \
              --model "$MODEL" \
              $SKIP_PERMS \
              --output-format text \
              > "$DOCS_DIR/fix_round_${FIX_COUNT}.md"

            echo -e "${GREEN}   ✅ 수정 완료 → docs_improvement/fix_round_${FIX_COUNT}.md${NC}"
        fi
    fi

    echo ""
done

if [ "$HAS_BUGS" = true ]; then
    echo -e "${RED}╔══════════════════════════════════════════╗${NC}"
    echo -e "${RED}║  ⚠️  ${MAX_FIX_LOOPS}회 수정 후에도 버그 남아있음        ║${NC}"
    echo -e "${RED}╚══════════════════════════════════════════╝${NC}"
    echo ""
fi

# ============================================================
# Phase 4: ⭐ 품질 진화 루프
# ============================================================
EVOLUTION_COUNT=1
QUALITY_PASS=false
BEST_SCORE=0
BEST_EVOLUTION=1

while [ $EVOLUTION_COUNT -le $MAX_EVOLUTION ] && [ "$QUALITY_PASS" = false ]; do

    echo ""
    echo -e "${MAGENTA}╔══════════════════════════════════════════╗${NC}"
    echo -e "${MAGENTA}║  ⭐ 품질 평가 (라운드 ${EVOLUTION_COUNT}/${MAX_EVOLUTION})              ║${NC}"
    echo -e "${MAGENTA}╚══════════════════════════════════════════╝${NC}"

    REQUIREMENTS=$(cat "$DOCS_DIR/improvement_requirements.md")

    QUALITY_EVAL=$(claude -p "당신은 세계적인 수준의 소프트웨어 평론가입니다.
절대로 관대하지 마세요. '괜찮다'는 불합격입니다. '정말 좋다'만 합격입니다.

원본 프로젝트: $ORIGINAL_DIR
개선본 프로젝트: $IMPROVED_DIR

두 프로젝트를 비교하면서, 개선본을 4가지 기준으로 평가하세요.

=== 개선 요구사항 ===
$REQUIREMENTS
=== 끝 ===

## 평가 기준 (각 10점 만점)

### 1. 기능 완성도 (10점)
- 요구된 개선사항이 모두 반영되었는가?
- 기존 기능이 깨지지 않고 보존되었는가?

### 2. 코드 품질 (10점)
- 원본 대비 코드 구조가 개선되었는가?
- 중복 제거, 에러 처리가 잘 되어 있는가?

### 3. 독창성 (10점)
- 단순한 땜질이 아니라 근본적인 개선인가?
- 창의적이고 영리한 해결법이 있는가?

### 4. 사용자 경험 (10점)
- 실제 사용자 입장에서 원본보다 확실히 나아졌는가?
- 에러 메시지, UI, 성능 등이 개선되었는가?

## 출력 포맷

# 품질 평가 (라운드 ${EVOLUTION_COUNT})
## 점수
- 기능 완성도: [X]/10
- 코드 품질: [X]/10
- 독창성: [X]/10
- 사용자 경험: [X]/10
- 종합 점수: [X]/10

## 원본 대비 개선된 점
## 아직 아쉬운 점
## 다음 라운드에서 시도할 완전히 다른 접근법

## 종합 판정: PASS / FAIL
(종합 점수 ${QUALITY_THRESHOLD} 이상이면 PASS)
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text)

    echo "$QUALITY_EVAL" > "$DOCS_DIR/quality_eval_round_${EVOLUTION_COUNT}.md"
    echo -e "${GREEN}✅ 품질 평가 완료${NC}"

    SCORE=$(echo "$QUALITY_EVAL" | grep -oP '종합 점수:\s*\K[0-9]+' || echo "0")
    echo -e "${MAGENTA}   📊 라운드 ${EVOLUTION_COUNT} 종합 점수: ${SCORE}/10${NC}"

    if [ "$SCORE" -gt "$BEST_SCORE" ]; then
        BEST_SCORE=$SCORE
        BEST_EVOLUTION=$EVOLUTION_COUNT
        # 베스트 버전 백업
        rsync -a --delete "$IMPROVED_DIR/" "${IMPROVED_DIR}_best/" 2>/dev/null || true
        echo -e "${GREEN}   🏆 현재 베스트: 라운드 ${BEST_EVOLUTION} (${BEST_SCORE}점)${NC}"
    fi

    if echo "$QUALITY_EVAL" | grep -qi "종합 판정.*PASS"; then
        QUALITY_PASS=true
        echo -e "${GREEN}   🎉 품질 기준 달성!${NC}"
    elif [ $EVOLUTION_COUNT -lt $MAX_EVOLUTION ]; then
        EVOLUTION_COUNT=$((EVOLUTION_COUNT + 1))
        echo -e "${MAGENTA}   🧬 품질 미달 — 라운드 ${EVOLUTION_COUNT}으로 진화합니다${NC}"

        # 원본에서 다시 복사해서 새로운 개선 시도
        rsync -a --delete \
            --exclude='node_modules' --exclude='.git' --exclude='__pycache__' \
            "$ORIGINAL_DIR/" "$IMPROVED_DIR/"
        mkdir -p "$DOCS_DIR"

        # 이전 라운드들의 평가를 넘겨서 다른 접근을 유도
        run_analysis_and_planning "이전 ${EVOLUTION_COUNT-1}개 라운드의 품질 평가 참고:
$(cat "$DOCS_DIR"/quality_eval_round_*.md 2>/dev/null)

이전 접근법과 완전히 다른 방법을 시도하세요."
        run_improvement

        # 새 라운드도 버그 검증
        FIX_COUNT=0
        HAS_BUGS=true
        PREV_BUG_SUMMARY=""
        SAME_BUG_COUNT=0
        rm -f "$DOCS_DIR"/fix_round_*.md "$DOCS_DIR"/eval_round_*.md

        while [ "$HAS_BUGS" = true ] && [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; do
            FIX_COUNT=$((FIX_COUNT + 1))
            EVAL_RESULT=$(claude -p "회의적인 QA 엔지니어로서 프로젝트를 검증하세요.
프로젝트 위치: $IMPROVED_DIR
반드시 직접 실행하고 확인하세요.
# 검증 결과
## 실행 결과: 성공 / 실패
## 발견된 버그 (없으면 '없음')
## 종합 판정: PASS / FAIL
## 버그 요약 키워드:" \
              --model "$MODEL" $SKIP_PERMS --output-format text)

            echo "$EVAL_RESULT" > "$DOCS_DIR/eval_round_${FIX_COUNT}.md"

            if echo "$EVAL_RESULT" | grep -qi "종합 판정.*PASS"; then
                HAS_BUGS=false
            elif [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; then
                claude -p "버그를 수정하세요. 프로젝트: $IMPROVED_DIR
=== 검증 결과 ===
$EVAL_RESULT
=== 끝 ===" \
                  --model "$MODEL" $SKIP_PERMS --output-format text \
                  > "$DOCS_DIR/fix_round_${FIX_COUNT}.md"
            fi
        done
    fi
done

# 베스트 버전이 현재가 아니면 복원
if [ "$QUALITY_PASS" = false ] && [ -d "${IMPROVED_DIR}_best" ]; then
    rsync -a --delete "${IMPROVED_DIR}_best/" "$IMPROVED_DIR/"
    echo -e "${YELLOW}   베스트 버전(라운드 ${BEST_EVOLUTION})으로 복원${NC}"
fi
rm -rf "${IMPROVED_DIR}_best" 2>/dev/null || true

# ============================================================
# Phase 5: 원본 vs 개선본 최종 비교 리포트
# ============================================================
echo ""
echo -e "${BLUE}📊 Phase 5: 최종 비교 리포트 작성 중...${NC}"

claude -p "시니어 개발자이자 기술 리뷰어로서 두 프로젝트를 비교하세요.
- 원본: $ORIGINAL_DIR
- 개선본: $IMPROVED_DIR

양쪽의 주요 파일을 읽고 비교 분석하세요.

# 최종 비교 리포트
## 변경 요약
## 개선된 점 (before → after)
## 기존 기능 보존 확인
## 마이그레이션 가이드
## 최종 평가 (10점 만점)
" \
  --model "$MODEL" \
  $SKIP_PERMS \
  --output-format text \
  > "$DOCS_DIR/comparison_report.md"

echo -e "${GREEN}✅ 비교 리포트 완료${NC}"

# ============================================================
# 최종 보고
# ============================================================
echo ""
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  📊 최종 보고                              ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
echo ""
echo -e "  📁 원본:          $ORIGINAL_DIR"
echo -e "  📁 개선본:        ${MAGENTA}$IMPROVED_DIR${NC}"
echo ""
echo -e "  ${MAGENTA}🧬 진화 기록:${NC}"
for i in $(seq 1 $EVOLUTION_COUNT); do
    V_SCORE=$(grep -oP '종합 점수:\s*\K[0-9]+' "$DOCS_DIR/quality_eval_round_${i}.md" 2>/dev/null || echo "?")
    if [ "$i" -eq "$BEST_EVOLUTION" ]; then
        echo -e "    🏆 라운드 ${i}: ${V_SCORE}/10 ← 최종 선정"
    else
        echo -e "    📦 라운드 ${i}: ${V_SCORE}/10"
    fi
done
echo ""
echo -e "  총 진화 라운드:   ${EVOLUTION_COUNT}회"
echo -e "  최고 점수:        ${BEST_SCORE}/10"
echo ""

if [ "$QUALITY_PASS" = true ]; then
    echo -e "${GREEN}  ✅ 최종 결과: 품질 기준 달성 (${QUALITY_THRESHOLD}/10 이상)${NC}"
else
    echo -e "${YELLOW}  ⚠️  최종 결과: 최고 점수 ${BEST_SCORE}/10 (목표: ${QUALITY_THRESHOLD}/10)${NC}"
fi

echo ""
echo -e "${GREEN}  👉 개선본이 마음에 들면 원본을 교체하세요:${NC}"
echo -e "     mv \"$ORIGINAL_DIR\" \"${ORIGINAL_DIR}_backup\""
echo -e "     mv \"$IMPROVED_DIR\" \"$ORIGINAL_DIR\""
echo ""
echo -e "${BLUE}══════════════════════════════════════════${NC}"
