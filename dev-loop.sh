#!/bin/bash
# ============================================================
# 🔄 dev-loop.sh — 자동 개발 루프 v3 (Evolution Pattern)
#
# 사용법:
#   chmod +x dev-loop.sh
#   ./dev-loop.sh "쿠팡 골드박스 크롤러 만들어줘"
#
# 작동 방식:
#   Phase 0. 요구사항 인터뷰 (사용자 입력 필요 — 여기만!)
#   Phase 1. 기획
#   Phase 2. 구현
#   Phase 3. 버그 검증 → 버그 있으면 Phase 2로 (최대 7회)
#   Phase 4. ⭐ 품질 진화 루프 (NEW!)
#            → "뻔하다/부족하다" → 버전 저장 + 다른 접근법으로 재도전
#            → "좋다" → 다음 단계
#   Phase 5. 전체 버전 중 베스트 선정 + 최종 폴리싱
#   → 완료
#
# v2 → v3 변경점:
#   - 품질 진화 루프 추가 (매 버전을 저장하고 더 나은 버전을 탐색)
#   - 4가지 품질 기준 도입 (기능/코드/독창성/UX)
#   - "다른 접근법으로 다시" 메커니즘 (창의적 도약 유도)
#   - 전체 버전 비교 후 베스트 선정
# ============================================================

set -e

# ---- 설정 ----
MAX_FIX_LOOPS=7          # 버그 수정 최대 반복 횟수
MAX_REPLAN=2             # 버그 재기획 최대 횟수
STUCK_THRESHOLD=3        # 같은 버그 반복 시 재기획 트리거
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
VERSIONS_DIR="$PROJECT_DIR/versions"
REPLAN_COUNT=0
EVOLUTION_COUNT=0
BEST_VERSION=0
BEST_SCORE=0

mkdir -p "$DOCS_DIR"
mkdir -p "$VERSIONS_DIR"

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  🔄 자동 개발 루프 v3 (Evolution)         ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
echo -e "요청: ${GREEN}$USER_REQUEST${NC}"
echo -e "모델: ${CYAN}$MODEL${NC} | 버그수정: ${CYAN}${MAX_FIX_LOOPS}회${NC} | 진화: ${CYAN}${MAX_EVOLUTION}회${NC} | 목표점수: ${CYAN}${QUALITY_THRESHOLD}/10${NC}"
echo ""

# ============================================================
# Phase 0: 요구사항 인터뷰
# ============================================================
echo -e "${CYAN}💬 Phase 0: 요구사항 정리 중...${NC}"
echo -e "${CYAN}   (이 단계에서만 입력이 필요합니다. 이후는 전자동!)${NC}"
echo ""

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

DETAILED_REQUEST=$(claude -p "사용자의 원래 요청:
\"$USER_REQUEST\"

질문과 답변:
$QUESTIONS

사용자 답변: $USER_ANSWERS

위 정보를 종합하여 상세 요구사항서를 작성하세요.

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

## 품질 기준 (이것을 만족해야 완성)
- 기능 완성도: [구체적 기준]
- 사용자 경험: [구체적 기준]
- 코드 품질: [구체적 기준]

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
# 함수 정의
# ============================================================

# ---- Phase 1: 기획 ----
run_planning() {
    local REPLAN_REASON="$1"
    local VERSION="$2"

    if [ -z "$REPLAN_REASON" ]; then
        echo -e "${YELLOW}📋 Phase 1: 기획 중... (버전 ${VERSION})${NC}"
    else
        echo -e "${YELLOW}📋 Phase 1: 재기획 중... (버전 ${VERSION})${NC}"
    fi

    REQUIREMENTS=$(cat "$DOCS_DIR/requirements.md")

    # 이전 버전들의 평가 기록을 수집 — 핵심: 이전 시도의 교훈을 전달
    local PREV_VERSIONS_CONTEXT=""
    for i in $(seq 1 $((VERSION - 1))); do
        local EVAL_FILE="$VERSIONS_DIR/v${i}/quality_eval.md"
        if [ -f "$EVAL_FILE" ]; then
            PREV_VERSIONS_CONTEXT="$PREV_VERSIONS_CONTEXT

=== 버전 ${i}의 품질 평가 ===
$(cat "$EVAL_FILE")
=== 끝 ==="
        fi
    done

    local EVOLUTION_CONTEXT=""
    if [ -n "$PREV_VERSIONS_CONTEXT" ]; then
        EVOLUTION_CONTEXT="

⚠️ 중요: 아래는 이전 버전들의 품질 평가입니다.
이전 버전들의 문제점을 반복하지 마세요.
이전 버전과 완전히 다른 접근법, 다른 구조, 다른 디자인 패턴을 시도하세요.
'조금 더 나은' 게 아니라 '근본적으로 다른' 방식을 선택하세요.
$PREV_VERSIONS_CONTEXT"
    fi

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
=== 끝 ===$REPLAN_CONTEXT$EVOLUTION_CONTEXT

이것은 버전 ${VERSION}입니다.
$([ "$VERSION" -gt 1 ] && echo "이전 버전들과 근본적으로 다른 접근법을 사용하세요. 같은 기술 스택이라도 아키텍처, 디자인 패턴, 데이터 흐름을 완전히 다르게 설계하세요.")

다음 포맷으로 작성하세요:

# 기능명세서 (버전 ${VERSION})
## 목표
[한 줄 요약]

## 이 버전의 차별점
[이전 버전과 무엇이 다른지 — 첫 버전이면 '초기 버전' 기재]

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
[예상되는 문제점과 대응 전략]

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

# ---- Phase 2: 구현 ----
run_implementation() {
    local VERSION="$1"
    echo -e "${YELLOW}🔨 Phase 2: 구현 중... (버전 ${VERSION})${NC}"

    PLAN_CONTENT=$(cat "$DOCS_DIR/plan.md")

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
7. '그냥 돌아가는 코드'가 아니라 '잘 만든 코드'를 목표로 하세요

구현 완료 후 다음 내용을 출력하세요:
- 생성/수정한 파일 목록
- 실행 방법
- 이 버전에서 자랑할 만한 점
- 알려진 제한사항
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text \
      > "$DOCS_DIR/implementation.md"

    echo -e "${GREEN}✅ 구현 완료 → docs/implementation.md${NC}"
    echo ""
}

# ---- Phase 3: 버그 검증 루프 ----
run_bug_fix_loop() {
    local VERSION="$1"
    local FIX_COUNT=0
    local HAS_BUGS=true
    local PREV_BUG_SUMMARY=""
    local SAME_BUG_COUNT=0
    local REPLAN_COUNT_LOCAL=0

    # 이전 라운드의 fix 기록 정리
    rm -f "$DOCS_DIR"/fix_round_*.md
    rm -f "$DOCS_DIR"/eval_round_*.md

    while [ "$HAS_BUGS" = true ] && [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; do
        FIX_COUNT=$((FIX_COUNT + 1))

        echo -e "${YELLOW}   🔍 버그 검증 ${FIX_COUNT}/${MAX_FIX_LOOPS}회차 (버전 ${VERSION})${NC}"

        EVAL_RESULT=$(claude -p "당신은 회의적인 QA 엔지니어입니다.
남이 만든 코드를 리뷰하는 마음으로 냉정하게 평가하세요.
'아마 잘 될 것이다'라고 넘어가는 것은 금지입니다.

이 프로젝트의 코드를 검증하세요:

1. 프로젝트의 모든 파일을 읽고 구조를 파악
2. 필요한 패키지를 설치
3. 메인 스크립트를 직접 실행
4. 에러가 발생하면 정확한 에러 메시지와 traceback 기록
5. 정상 실행되면 출력 결과가 요구사항에 맞는지 확인
6. 엣지 케이스 테스트
7. 코드 품질 문제 체크

반드시 직접 실행하고 확인하세요.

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

## 종합 판정: PASS / FAIL
## 버그 요약 키워드: [핵심 키워드]
" \
          --model "$MODEL" \
          $SKIP_PERMS \
          --output-format text)

        echo "$EVAL_RESULT" > "$DOCS_DIR/eval_round_${FIX_COUNT}.md"

        if echo "$EVAL_RESULT" | grep -qi "종합 판정.*PASS"; then
            HAS_BUGS=false
            echo -e "${GREEN}   ✅ 버그 검증 통과!${NC}"
        else
            echo -e "${RED}   🐛 버그 발견${NC}"

            CURRENT_BUG_SUMMARY=$(echo "$EVAL_RESULT" | grep -i "버그 요약 키워드" || echo "")
            if [ -n "$PREV_BUG_SUMMARY" ] && [ "$CURRENT_BUG_SUMMARY" = "$PREV_BUG_SUMMARY" ]; then
                SAME_BUG_COUNT=$((SAME_BUG_COUNT + 1))
            else
                SAME_BUG_COUNT=1
            fi
            PREV_BUG_SUMMARY="$CURRENT_BUG_SUMMARY"

            NEEDS_REPLAN=false
            if echo "$EVAL_RESULT" | grep -qi "구조적문제여부.*YES"; then NEEDS_REPLAN=true; fi
            if [ $SAME_BUG_COUNT -ge $STUCK_THRESHOLD ]; then NEEDS_REPLAN=true; fi

            if [ "$NEEDS_REPLAN" = true ] && [ $REPLAN_COUNT_LOCAL -lt $MAX_REPLAN ]; then
                REPLAN_COUNT_LOCAL=$((REPLAN_COUNT_LOCAL + 1))
                run_planning "$EVAL_RESULT" "$VERSION"
                run_implementation "$VERSION"
                SAME_BUG_COUNT=0
                PREV_BUG_SUMMARY=""
            elif [ $FIX_COUNT -lt $MAX_FIX_LOOPS ]; then
                claude -p "다음 검증 결과에서 발견된 버그들을 수정하세요.

=== 검증 결과 ===
$EVAL_RESULT
=== 끝 ===

수정 규칙:
1. 심각도가 높은 버그부터 순서대로 수정
2. 수정할 때 다른 기능을 건드리지 않도록 주의
3. 수정 후 해당 부분이 동작하는지 직접 실행해서 확인
4. 이전에 같은 버그를 고쳤다면 다른 접근법을 시도
" \
                  --model "$MODEL" \
                  $SKIP_PERMS \
                  --output-format text \
                  > "$DOCS_DIR/fix_round_${FIX_COUNT}.md"
            fi
        fi
    done

    # 리턴: 버그 없음=0, 버그 있음=1
    [ "$HAS_BUGS" = false ] && return 0 || return 1
}

# ---- 버전 스냅샷 저장 ----
save_version_snapshot() {
    local VERSION="$1"
    local VERSION_DIR="$VERSIONS_DIR/v${VERSION}"
    mkdir -p "$VERSION_DIR"

    # 소스 코드 복사 (docs, versions 제외)
    rsync -a \
        --exclude='docs' \
        --exclude='versions' \
        --exclude='node_modules' \
        --exclude='__pycache__' \
        --exclude='.git' \
        "$PROJECT_DIR/" "$VERSION_DIR/source/"

    # 문서 복사
    cp "$DOCS_DIR/plan.md" "$VERSION_DIR/" 2>/dev/null || true
    cp "$DOCS_DIR/implementation.md" "$VERSION_DIR/" 2>/dev/null || true

    echo -e "${CYAN}   💾 버전 ${VERSION} 스냅샷 저장됨 → versions/v${VERSION}/${NC}"
}

# ============================================================
# 메인 루프 시작
# ============================================================

# ---- 첫 번째 버전 ----
EVOLUTION_COUNT=1

run_planning "" "$EVOLUTION_COUNT"
run_implementation "$EVOLUTION_COUNT"

if run_bug_fix_loop "$EVOLUTION_COUNT"; then
    # 버그 없이 통과 — 품질 평가 루프로 진행
    save_version_snapshot "$EVOLUTION_COUNT"
else
    echo -e "${RED}버전 ${EVOLUTION_COUNT}: 버그 수정 실패. 다음 버전으로 넘어갑니다.${NC}"
    save_version_snapshot "$EVOLUTION_COUNT"
fi

# ============================================================
# Phase 4: ⭐ 품질 진화 루프
# ============================================================
QUALITY_PASS=false

while [ $EVOLUTION_COUNT -le $MAX_EVOLUTION ] && [ "$QUALITY_PASS" = false ]; do

    echo ""
    echo -e "${MAGENTA}╔══════════════════════════════════════════╗${NC}"
    echo -e "${MAGENTA}║  ⭐ Phase 4: 품질 평가 (버전 ${EVOLUTION_COUNT}/${MAX_EVOLUTION})        ║${NC}"
    echo -e "${MAGENTA}╚══════════════════════════════════════════╝${NC}"

    REQUIREMENTS=$(cat "$DOCS_DIR/requirements.md")

    QUALITY_EVAL=$(claude -p "당신은 세계적인 수준의 소프트웨어 평론가입니다.
절대로 관대하지 마세요. '괜찮다'는 불합격입니다. '정말 좋다'만 합격입니다.

이 프로젝트를 다음 4가지 기준으로 평가하세요.
각 기준은 10점 만점입니다.

프로젝트의 모든 코드를 읽고 실행한 후 평가하세요.

=== 요구사항 ===
$REQUIREMENTS
=== 끝 ===

## 평가 기준

### 1. 기능 완성도 (10점)
- 요구사항의 모든 기능이 빠짐없이 구현되었는가?
- 각 기능이 엣지 케이스까지 처리하는가?
- 에러 상황에서 우아하게 실패하는가?

### 2. 코드 품질 (10점)
- 코드가 읽기 쉽고 유지보수 가능한가?
- 중복이 없고 구조가 깔끔한가?
- 적절한 디자인 패턴을 사용했는가?
- 설정값이 하드코딩 없이 분리되어 있는가?

### 3. 독창성 (10점)
- AI가 만든 뻔한 보일러플레이트 코드가 아닌가?
- 창의적인 해결법이나 영리한 설계가 있는가?
- '그냥 돌아가는 코드'가 아니라 '잘 설계된 코드'인가?
- 다른 개발자가 보고 감탄할 만한 부분이 있는가?

### 4. 사용자 경험 (10점)
- 실제 사용자 입장에서 편리한가?
- 출력/UI가 직관적이고 보기 좋은가?
- 설치와 실행이 간단한가?
- 에러 메시지가 이해하기 쉬운가?

## 출력 포맷

# 품질 평가 (버전 ${EVOLUTION_COUNT})

## 점수
- 기능 완성도: [X]/10
- 코드 품질: [X]/10
- 독창성: [X]/10
- 사용자 경험: [X]/10
- 종합 점수: [X]/10

## 잘된 점
- [구체적으로]

## 치명적 문제
- [반드시 고쳐야 할 것]

## 아쉬운 점
- [있으면 더 좋을 것]

## 다음 버전에서 시도해볼 만한 완전히 다른 접근법
[현재 방식을 완전히 버리고 시도해볼 수 있는 대안적 접근. 다른 아키텍처, 다른 라이브러리, 다른 패러다임 등을 구체적으로 제안]

## 종합 판정: PASS / FAIL
(종합 점수 ${QUALITY_THRESHOLD} 이상이면 PASS)
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text)

    # 버전별 평가 저장
    local VERSION_DIR="$VERSIONS_DIR/v${EVOLUTION_COUNT}"
    mkdir -p "$VERSION_DIR"
    echo "$QUALITY_EVAL" > "$VERSION_DIR/quality_eval.md"
    echo "$QUALITY_EVAL" > "$DOCS_DIR/quality_eval_v${EVOLUTION_COUNT}.md"

    echo -e "${GREEN}✅ 품질 평가 완료 → versions/v${EVOLUTION_COUNT}/quality_eval.md${NC}"

    # 종합 점수 추출
    SCORE=$(echo "$QUALITY_EVAL" | grep -oP '종합 점수:\s*\K[0-9]+' || echo "0")
    echo -e "${MAGENTA}   📊 버전 ${EVOLUTION_COUNT} 종합 점수: ${SCORE}/10${NC}"

    # 베스트 버전 업데이트
    if [ "$SCORE" -gt "$BEST_SCORE" ]; then
        BEST_SCORE=$SCORE
        BEST_VERSION=$EVOLUTION_COUNT
        echo -e "${GREEN}   🏆 현재 베스트 버전: v${BEST_VERSION} (${BEST_SCORE}점)${NC}"
    fi

    # PASS/FAIL 판정
    if echo "$QUALITY_EVAL" | grep -qi "종합 판정.*PASS"; then
        QUALITY_PASS=true
        echo -e "${GREEN}   🎉 품질 기준 달성!${NC}"
    elif [ $EVOLUTION_COUNT -lt $MAX_EVOLUTION ]; then
        # ---- 다음 버전으로 진화 ----
        EVOLUTION_COUNT=$((EVOLUTION_COUNT + 1))

        echo -e "${MAGENTA}   🧬 품질 미달 — 버전 ${EVOLUTION_COUNT}으로 진화합니다${NC}"
        echo -e "${MAGENTA}   💡 이전 버전의 교훈을 반영하여 완전히 다른 접근법을 시도합니다${NC}"
        echo ""

        # 이전 버전의 코드를 정리 (새로운 시작)
        # 소스 파일만 삭제, docs와 versions는 유지
        find "$PROJECT_DIR" -maxdepth 1 \
            ! -name 'docs' \
            ! -name 'versions' \
            ! -name 'dev-loop.sh' \
            ! -name 'improve-loop.sh' \
            ! -name '.' \
            -type f -delete 2>/dev/null || true

        find "$PROJECT_DIR" -maxdepth 1 \
            ! -name 'docs' \
            ! -name 'versions' \
            ! -name '.' \
            ! -name '..' \
            -type d -exec rm -rf {} + 2>/dev/null || true

        # 새 버전 기획 + 구현 + 버그 수정
        run_planning "" "$EVOLUTION_COUNT"
        run_implementation "$EVOLUTION_COUNT"

        if run_bug_fix_loop "$EVOLUTION_COUNT"; then
            save_version_snapshot "$EVOLUTION_COUNT"
        else
            echo -e "${RED}   버전 ${EVOLUTION_COUNT}: 버그 수정 실패${NC}"
            save_version_snapshot "$EVOLUTION_COUNT"
        fi
    else
        echo -e "${YELLOW}   최대 진화 횟수(${MAX_EVOLUTION}) 도달${NC}"
    fi
done

# ============================================================
# Phase 5: 베스트 버전 선정 + 최종 폴리싱
# ============================================================
echo ""
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  🏆 Phase 5: 베스트 버전 선정              ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"

if [ $EVOLUTION_COUNT -gt 1 ]; then
    # 여러 버전이 있으면 전체 비교 후 베스트 선정
    echo -e "${YELLOW}📊 전체 ${EVOLUTION_COUNT}개 버전 비교 중...${NC}"

    # 모든 버전의 평가를 모아서 비교
    ALL_EVALS=""
    for i in $(seq 1 $EVOLUTION_COUNT); do
        EVAL_FILE="$VERSIONS_DIR/v${i}/quality_eval.md"
        if [ -f "$EVAL_FILE" ]; then
            ALL_EVALS="$ALL_EVALS

=== 버전 ${i} 평가 ===
$(cat "$EVAL_FILE")
=== 끝 ==="
        fi
    done

    FINAL_PICK=$(claude -p "다음은 같은 프로젝트의 여러 버전에 대한 품질 평가입니다.

$ALL_EVALS

가장 좋은 버전을 선택하고, 그 이유를 설명하세요.
단순히 점수가 높은 것이 아니라, 실제 사용 관점에서 가장 우수한 버전을 선택하세요.

# 최종 선정
## 선정된 버전: v[번호]
## 선정 이유: [구체적 이유]
## 버전별 비교 요약:
| 버전 | 점수 | 강점 | 약점 |
|------|------|------|------|
| v1 | | | |
| v2 | | | |
...
" \
      --model "$MODEL" \
      $SKIP_PERMS \
      --output-format text)

    echo "$FINAL_PICK" > "$DOCS_DIR/final_selection.md"

    # 선정된 버전 번호 추출
    SELECTED=$(echo "$FINAL_PICK" | grep -oP '선정된 버전:\s*v\K[0-9]+' || echo "$BEST_VERSION")

    echo -e "${GREEN}🏆 최종 선정: 버전 ${SELECTED} (${EVOLUTION_COUNT}개 버전 중)${NC}"

    # 선정된 버전의 소스를 프로젝트 루트로 복원
    if [ -d "$VERSIONS_DIR/v${SELECTED}/source" ]; then
        # 현재 소스 정리
        find "$PROJECT_DIR" -maxdepth 1 \
            ! -name 'docs' \
            ! -name 'versions' \
            ! -name 'dev-loop.sh' \
            ! -name 'improve-loop.sh' \
            ! -name '.' \
            -type f -delete 2>/dev/null || true

        find "$PROJECT_DIR" -maxdepth 1 \
            ! -name 'docs' \
            ! -name 'versions' \
            ! -name '.' \
            ! -name '..' \
            -type d -exec rm -rf {} + 2>/dev/null || true

        # 베스트 버전 복원
        rsync -a "$VERSIONS_DIR/v${SELECTED}/source/" "$PROJECT_DIR/"
        echo -e "${GREEN}✅ 버전 ${SELECTED}의 코드를 프로젝트 루트에 복원했습니다${NC}"
    fi
else
    SELECTED=1
fi

# ---- 최종 폴리싱 ----
echo ""
echo -e "${YELLOW}✨ 최종 폴리싱 중...${NC}"

claude -p "당신은 시니어 개발자입니다. 이것은 최종 단계입니다.

이 프로젝트의 코드를 마지막으로 다듬어주세요:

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
  > "$DOCS_DIR/final_polish.md"

echo -e "${GREEN}✅ 폴리싱 완료${NC}"

# ============================================================
# 최종 보고
# ============================================================
echo ""
echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  📊 최종 보고                              ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
echo ""
echo -e "  📝 요구사항:      docs/requirements.md"
echo -e "  📋 기획서:        docs/plan.md"
echo -e "  🔨 구현 기록:     docs/implementation.md"
echo ""
echo -e "  ${MAGENTA}🧬 진화 기록:${NC}"
for i in $(seq 1 $EVOLUTION_COUNT); do
    SCORE_FILE="$VERSIONS_DIR/v${i}/quality_eval.md"
    V_SCORE=$(grep -oP '종합 점수:\s*\K[0-9]+' "$SCORE_FILE" 2>/dev/null || echo "?")
    if [ "$i" -eq "${SELECTED:-$BEST_VERSION}" ]; then
        echo -e "    🏆 버전 ${i}: ${V_SCORE}/10 ← 최종 선정"
    else
        echo -e "    📦 버전 ${i}: ${V_SCORE}/10"
    fi
done
echo ""
echo -e "  총 진화 횟수:    ${EVOLUTION_COUNT}회"
echo -e "  최종 선정 버전:  v${SELECTED:-$BEST_VERSION}"
echo -e "  최고 점수:       ${BEST_SCORE}/10"
echo ""

if [ "$QUALITY_PASS" = true ]; then
    echo -e "${GREEN}  ✅ 최종 결과: 품질 기준 달성 (${QUALITY_THRESHOLD}/10 이상)${NC}"
elif [ "$BEST_SCORE" -gt 0 ]; then
    echo -e "${YELLOW}  ⚠️  최종 결과: 최고 점수 ${BEST_SCORE}/10 (목표: ${QUALITY_THRESHOLD}/10)${NC}"
    echo -e "${YELLOW}     가장 좋은 버전(v${BEST_VERSION})으로 프로젝트가 구성되어 있습니다${NC}"
else
    echo -e "${RED}  ❌ 최종 결과: 수동 확인 필요${NC}"
fi

echo ""
echo -e "${BLUE}══════════════════════════════════════════${NC}"
