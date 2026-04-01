#!/bin/bash
# ============================================================
# 🔄 dev-loop.sh — 자동 개발 루프 v2 (Harness Pattern)
#
# 사용법:
#   chmod +x dev-loop.sh
#   ./dev-loop.sh "쿠팡 골드박스 크롤러 만들어줘"
#
# 작동 방식:
#   Phase 0. 요구사항 인터뷰 (사용자 입력 필요 — 여기만!)
#   Phase 1. 기획
#   Phase 2. 구현
#   Phase 3. 검증 → 버그 있으면 Phase 2로 (최대 7회)
#            → 같은 버그 3회 반복되면 Phase 1로 (재기획)
#   Phase 4. 개선
#   → 완료
#
# 사용자가 개입하는 구간: Phase 0뿐. 나머지는 전자동.
# ============================================================

set -e

# ---- 설정 ----
MAX_FIX_LOOPS=7          # 검증→수정 최대 반복 횟수
MAX_REPLAN=2             # 재기획 최대 횟수
STUCK_THRESHOLD=3        # 같은 버그 반복 시 재기획 트리거
MODEL="opus"             # 사용할 모델
SKIP_PERMS="--dangerously-skip-permissions"  # 권한 자동 승인

# ---- 색상 ----
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# ---- 입력 확인 ----
if [ -z "$1" ]; then
    echo -e "${RED}❌ 사용법: ./dev-loop.sh \"만들고 싶은 것을 설명하세요\"${NC}"
    echo ""
    echo "예시:"
    echo "  ./dev-loop.sh \"쿠팡 골드박스 크롤러\""
    echo "  ./dev-loop.sh \"회원가입 있는 블로그 웹앱\""
    echo "  ./dev-loop.sh \"엑셀 데이터를 대시보드로 보여주는 앱\""
    exit 1
fi

USER_REQUEST="$1"
PROJECT_DIR="$(pwd)"
DOCS_DIR="$PROJECT_DIR/docs"
REPLAN_COUNT=0

mkdir -p "$DOCS_DIR"

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  🔄 자동 개발 루프 v2                     ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
echo -e "요청: ${GREEN}$USER_REQUEST${NC}"
echo -e "모델: ${CYAN}$MODEL${NC} | 최대 수정: ${CYAN}${MAX_FIX_LOOPS}회${NC} | 재기획: ${CYAN}${MAX_REPLAN}회${NC}"
echo ""

# ============================================================
# Phase 0: 요구사항 인터뷰 (사용자 입력 필요한 유일한 구간)
# ============================================================
echo -e "${CYAN}💬 Phase 0: 요구사항 정리 중...${NC}"
echo -e "${CYAN}   (이 단계에서만 입력이 필요합니다. 이후는 전자동!)${NC}"
echo ""

# Claude가 핵심 질문 생성
QUESTIONS=$(claude -p "사용자가 다음과 같이 요청했습니다:

\"$USER_REQUEST\"

이 요청을 구체화하기 위해 반드시 알아야 할 핵심 질문 5개를 만드세요.
각 질문에는 번호가 있는 선택지 3~4개를 제공하세요.
사용자가 번호만 입력하면 되도록 만드세요.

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

# 답변을 기반으로 상세 요구사항서 생성
DETAILED_REQUEST=$(claude -p "사용자의 원래 요청:
\"$USER_REQUEST\"

질문과 답변:
$QUESTIONS

사용자 답변: $USER_ANSWERS

위 정보를 종합하여 상세 요구사항서를 작성하세요.
다음 포맷으로 작성하세요:

# 상세 요구사항서
## 프로젝트 개요
[무엇을 만드는지 2~3문장]

## 핵심 기능 (필수)
1. [기능]: [상세 설명]
2. ...

## 부가 기능 (있으면 좋은)
1. ...

## 기술 요구사항
- 데이터 형식:
- 실행 환경:
- 외부 서비스 연동:

## 제약 조건
- [주의할 점들]
" \
  --model "$MODEL" \
  $SKIP_PERMS \
  --output-format text)

echo "$DETAILED_REQUEST" > "$DOCS_DIR/requirements.md"
echo ""
echo -e "${GREEN}✅ 요구사항 정리 완료 → docs/requirements.md${NC}"
echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}  🚀 이제부터 전자동입니다. 완료될 때까지 기다려주세요!${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# ============================================================
# Phase 1: 기획 (Planner) — 재기획 시에도 여기로 돌아옴
# ============================================================
run_planning() {
    local REPLAN_REASON="$1"

    if [ -z "$REPLAN_REASON" ]; then
        echo -e "${YELLOW}📋 Phase 1: 기획 중...${NC}"
    else
        echo -e "${YELLOW}📋 Phase 1: 재기획 중... (사유: ${REPLAN_REASON})${NC}"
    fi

    REQUIREMENTS=$(cat "$DOCS_DIR/requirements.md")

    local REPLAN_CONTEXT=""
    if [ -n "$REPLAN_REASON" ]; then
        REPLAN_CONTEXT="

⚠️ 이전 기획으로 구현했으나 다음 문제가 반복 발생했습니다:
$REPLAN_REASON

이전 기획의 문제점을 분석하고, 구조나 접근 방식을 근본적으로 변경하세요.
이전 기획: $(cat "$DOCS_DIR/plan.md" 2>/dev/null || echo '없음')"
    fi

    claude -p "당신은 시니어 소프트웨어 아키텍트입니다.

다음 요구사항에 대해 기능명세서를 작성하세요. 코드는 절대 작성하지 마세요.

=== 요구사항 ===
$REQUIREMENTS
=== 끝 ===$REPLAN_CONTEXT

다음 포맷으로 작성하세요:

# 기능명세서
## 목표
[한 줄 요약]

## 기능 목록 (구현 순서대로)
1. [기능명]: [설명] — 우선순위: 높음/중간/낮음
2. ...

## 기술 스택
[선택한 기술과 선택 이유]

## 파일 구조
\`\`\`
프로젝트 폴더 구조
\`\`\`

## 주의사항
[크롤링 차단, 인증, 에러 핸들링 등 예상되는 문제점과 대응 전략]

## 구현 스프린트
- Sprint 1: [기능1, 기능2] — 예상 난이도
- Sprint 2: [기능3, 기능4] — 예상 난이도
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text \
      > "$DOCS_DIR/plan.md"

    echo -e "${GREEN}✅ 기획 완료 → docs/plan.md${NC}"
    echo ""
}

# 최초 기획
run_planning ""

# ============================================================
# Phase 2: 구현 (Generator)
# ============================================================
run_implementation() {
    echo -e "${YELLOW}🔨 Phase 2: 구현 중...${NC}"

    PLAN_CONTENT=$(cat "$DOCS_DIR/plan.md")

    # 이전 수정 기록이 있으면 포함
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

다음 기능명세서를 기반으로 코드를 구현하세요.

=== 기능명세서 ===
$PLAN_CONTENT
=== 끝 ===$FIX_CONTEXT

구현 규칙:
1. 명세서의 스프린트 순서대로 하나씩 구현
2. 각 기능 구현 후 해당 기능이 독립적으로 실행되는지 확인
3. 에러 핸들링을 반드시 포함 (try-except, retry 등)
4. 하드코딩 금지 — 설정값은 변수나 config로 분리
5. 필요한 패키지는 requirements.txt에 명시하고 자동 설치
6. 구현이 끝나면 실제로 실행해서 동작 확인

구현 완료 후 다음 내용을 출력하세요:
- 생성/수정한 파일 목록
- 실행 방법
- 알려진 제한사항
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text \
      > "$DOCS_DIR/implementation.md"

    echo -e "${GREEN}✅ 구현 완료 → docs/implementation.md${NC}"
    echo ""
}

run_implementation

# ============================================================
# Phase 3 ↔ Phase 2 루프 (+ 재기획 루프)
# ============================================================
FIX_COUNT=0
HAS_BUGS=true
PREV_BUG_SUMMARY=""
SAME_BUG_COUNT=0

while [ "$HAS_BUGS" = true ] && [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; do
    FIX_COUNT=$((FIX_COUNT + 1))

    echo -e "${YELLOW}🔍 Phase 3: 검증 중... (${FIX_COUNT}/${MAX_FIX_LOOPS}회차)${NC}"

    # 검증 에이전트 실행
    EVAL_RESULT=$(claude -p "당신은 회의적인 QA 엔지니어입니다.
남이 만든 코드를 리뷰하는 마음으로 냉정하게 평가하세요.
'아마 잘 될 것이다'라고 넘어가는 것은 금지입니다.

이 프로젝트의 코드를 검증하세요:

1. 먼저 프로젝트의 모든 파일을 읽고 구조를 파악
2. 필요한 패키지를 설치 (requirements.txt 기반)
3. 메인 스크립트를 직접 실행
4. 에러가 발생하면 정확한 에러 메시지와 traceback 기록
5. 정상 실행되면 출력 결과가 요구사항에 맞는지 확인
6. 엣지 케이스 테스트 (빈 데이터, 타임아웃, 잘못된 입력 등)
7. 코드 품질 문제 체크 (하드코딩, 에러 무시, 보안 문제 등)

반드시 직접 실행하고 확인하세요.

결과를 다음 포맷으로 출력하세요:

# 검증 결과
## 실행 결과: 성공 / 실패
## 발견된 버그
### Bug #1: [제목]
- 증상: [정확한 에러 메시지]
- 원인: [분석]
- 심각도: 치명적 / 높음 / 중간 / 낮음
- 수정방안: [구체적 방법]
- 구조적문제여부: YES / NO

(버그가 없으면 '없음')

## 코드 품질 이슈
- [이슈 목록]

## 종합 판정: PASS / FAIL
## 버그 요약 키워드: [핵심 키워드 나열 — 반복 감지용]
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text)

    echo "$EVAL_RESULT" > "$DOCS_DIR/eval_round_${FIX_COUNT}.md"
    echo -e "${GREEN}✅ 검증 완료 → docs/eval_round_${FIX_COUNT}.md${NC}"

    # PASS/FAIL 판정 확인
    if echo "$EVAL_RESULT" | grep -qi "종합 판정.*PASS"; then
        HAS_BUGS=false
        echo -e "${GREEN}🎉 검증 통과!${NC}"
    else
        echo -e "${RED}🐛 버그 발견 (${FIX_COUNT}/${MAX_FIX_LOOPS})${NC}"

        # ---- 같은 버그 반복 감지 ----
        CURRENT_BUG_SUMMARY=$(echo "$EVAL_RESULT" | grep -i "버그 요약 키워드" || echo "")

        if [ -n "$PREV_BUG_SUMMARY" ] && [ "$CURRENT_BUG_SUMMARY" = "$PREV_BUG_SUMMARY" ]; then
            SAME_BUG_COUNT=$((SAME_BUG_COUNT + 1))
            echo -e "${RED}   ⚠️ 같은 버그 ${SAME_BUG_COUNT}회 반복 감지${NC}"
        else
            SAME_BUG_COUNT=1
        fi
        PREV_BUG_SUMMARY="$CURRENT_BUG_SUMMARY"

        # ---- 구조적 문제 or 같은 버그 반복 → 재기획 ----
        NEEDS_REPLAN=false

        if echo "$EVAL_RESULT" | grep -qi "구조적문제여부.*YES"; then
            NEEDS_REPLAN=true
            echo -e "${RED}   🏗️ 구조적 문제 감지 → 재기획 필요${NC}"
        fi

        if [ $SAME_BUG_COUNT -ge $STUCK_THRESHOLD ]; then
            NEEDS_REPLAN=true
            echo -e "${RED}   🔄 같은 버그 ${STUCK_THRESHOLD}회 반복 → 재기획 필요${NC}"
        fi

        if [ "$NEEDS_REPLAN" = true ] && [ $REPLAN_COUNT -lt $MAX_REPLAN ]; then
            REPLAN_COUNT=$((REPLAN_COUNT + 1))
            echo -e "${YELLOW}   📋 재기획 시작 (${REPLAN_COUNT}/${MAX_REPLAN})${NC}"

            # Phase 1로 돌아감
            run_planning "$EVAL_RESULT"
            run_implementation
            SAME_BUG_COUNT=0
            PREV_BUG_SUMMARY=""

        elif [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; then
            # 일반 수정
            echo -e "${YELLOW}   🔧 수정 중...${NC}"

            claude -p "다음 검증 결과에서 발견된 버그들을 수정하세요.

=== 검증 결과 ===
$EVAL_RESULT
=== 끝 ===

수정 규칙:
1. 심각도가 높은 버그부터 순서대로 수정
2. 수정할 때 다른 기능을 건드리지 않도록 주의
3. 수정 후 해당 부분이 동작하는지 직접 실행해서 확인
4. 수정한 내용을 정리해서 출력

주의: 이전에 같은 버그를 고쳤다면 이번에는 다른 접근법을 시도하세요.
" \
              --model "$MODEL" \
              $SKIP_PERMS \
              --output-format text \
              > "$DOCS_DIR/fix_round_${FIX_COUNT}.md"

            echo -e "${GREEN}   ✅ 수정 완료 → docs/fix_round_${FIX_COUNT}.md${NC}"
        fi
    fi

    echo ""
done

# 최대 반복 횟수 초과 시
if [ "$HAS_BUGS" = true ]; then
    echo -e "${RED}╔══════════════════════════════════════════╗${NC}"
    echo -e "${RED}║  ⚠️  ${MAX_FIX_LOOPS}회 수정 후에도 버그 남아있음        ║${NC}"
    echo -e "${RED}║  docs/eval_round_${FIX_COUNT}.md 에서 확인하세요  ║${NC}"
    echo -e "${RED}╚══════════════════════════════════════════╝${NC}"
    echo ""
fi

# ============================================================
# Phase 4: 개선 (Improver) — 검증 통과한 경우만
# ============================================================
if [ "$HAS_BUGS" = false ]; then
    echo -e "${YELLOW}✨ Phase 4: 코드 개선 중...${NC}"

    claude -p "당신은 시니어 개발자입니다.

이 프로젝트의 코드를 리뷰하고 다음을 개선하세요:

1. 중복 코드 제거
2. 변수/함수명을 명확하게 정리
3. 에러 메시지를 사용자가 이해할 수 있게 개선
4. 필요한 곳에 한국어 주석 추가
5. README.md 작성 (실행 방법, 설정 방법, 예시)
6. .env.example 파일 생성 (환경변수가 있는 경우)

주의: 동작하는 로직은 변경하지 마세요. 품질 개선만 하세요.
개선 후 반드시 다시 실행해서 정상 동작 확인하세요.
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text \
      > "$DOCS_DIR/improvements.md"

    echo -e "${GREEN}✅ 개선 완료 → docs/improvements.md${NC}"
    echo ""
fi

# ============================================================
# 최종 보고
# ============================================================
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  📊 최종 보고                              ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
echo ""
echo -e "  📝 요구사항:     docs/requirements.md"
echo -e "  📋 기획서:       docs/plan.md"
echo -e "  🔨 구현 기록:    docs/implementation.md"
echo -e "  🔍 검증 결과:    docs/eval_round_*.md"

FIX_FILES=$(ls "$DOCS_DIR"/fix_round_*.md 2>/dev/null | wc -l)
if [ "$FIX_FILES" -gt 0 ]; then
    echo -e "  🔧 수정 기록:    docs/fix_round_*.md (${FIX_FILES}건)"
fi

if [ "$HAS_BUGS" = false ]; then
    echo -e "  ✨ 개선 기록:    docs/improvements.md"
fi

echo ""
echo -e "  검증→수정 루프: ${FIX_COUNT}회"
echo -e "  재기획 횟수:    ${REPLAN_COUNT}회"
echo ""

if [ "$HAS_BUGS" = false ]; then
    echo -e "${GREEN}  ✅ 최종 결과: 성공${NC}"
else
    echo -e "${RED}  ⚠️  최종 결과: 수동 확인 필요${NC}"
fi

echo ""
echo -e "${BLUE}══════════════════════════════════════════${NC}"
