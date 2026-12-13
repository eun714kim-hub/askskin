"""AskSkin AI 서버 (FastAPI + Roboflow + Gemini)

- POST /api/v1/analyze : 피부 사진 → Roboflow 여드름 탐지(유형·신뢰도·위치)
                         + Gemini(선택) 로 점수·붉은기·요약·관리법 생성
- POST /api/v1/chat    : 분석 JSON 을 System Instruction 에 주입한 맞춤 상담 (Gemini)

키는 .env 에만 둡니다 (앱에 하드코딩 금지).
- ROBOFLOW_API_KEY 없음 → Gemini 단독 분석 또는 MOCK
- GEMINI_API_KEY  없음 → 요약/관리법은 규칙 기반, 챗봇은 MOCK
"""

from __future__ import annotations

import asyncio
import io
import json
import logging
import os
import random
from collections import Counter
from typing import Any, Literal, Optional

from dotenv import load_dotenv

load_dotenv()  # skin_detector 가 import 시점에 환경변수를 읽으므로 먼저 호출

from fastapi import FastAPI, File, HTTPException, UploadFile  # noqa: E402
from fastapi.middleware.cors import CORSMiddleware  # noqa: E402
from pydantic import BaseModel  # noqa: E402

import skin_detector  # noqa: E402

logging.basicConfig(level=logging.INFO)
log = logging.getLogger("askskin")

MODEL = os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite")
API_KEY = os.getenv("GEMINI_API_KEY")
MAX_UPLOAD = 8 * 1024 * 1024

client = None
if API_KEY:
    from google import genai
    from google.genai import errors as genai_errors
    from google.genai import types

    client = genai.Client(api_key=API_KEY)

# Gemini 가 일시적으로 붐빌 때(503 high demand 등) 자동 재시도
GEMINI_RETRIES = int(os.getenv("GEMINI_RETRIES", "2"))
_RETRYABLE = {500, 502, 503, 504}
BUSY_MESSAGE = "AI 서버가 잠시 붐벼요. 잠시 후 다시 시도해 주세요."


def _is_busy(e: Exception) -> bool:
    """Gemini 쪽 일시 오류(과부하·서버 오류)인지."""
    return client is not None and isinstance(e, genai_errors.APIError) and e.code in _RETRYABLE


async def _generate(**kwargs):
    """client.aio.models.generate_content + 일시 오류 시 지수 백오프 재시도 (1초, 2초 …)."""
    for attempt in range(GEMINI_RETRIES + 1):
        try:
            return await client.aio.models.generate_content(**kwargs)
        except Exception as e:  # noqa: BLE001
            if not _is_busy(e) or attempt == GEMINI_RETRIES:
                raise
            delay = 2**attempt + random.uniform(0, 0.5)
            log.warning("gemini %s — %.1f초 후 재시도 (%d/%d)", e.code, delay, attempt + 1, GEMINI_RETRIES)
            await asyncio.sleep(delay)


def _ai_error(prefix: str, e: Exception) -> HTTPException:
    """앱에 보여 줄 오류. 붐빔은 503 + 한국어 안내, 그 외는 502."""
    if _is_busy(e):
        return HTTPException(503, BUSY_MESSAGE)
    return HTTPException(502, f"{prefix}: {e}")

app = FastAPI(title="AskSkin AI API", version="1.1.0")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


# ------------------------------------------------------------------ 스키마


class Trouble(BaseModel):
    type: str
    confidence: float
    area: str
    bbox: Optional[list[float]] = None  # [x1, y1, x2, y2], 0~1000
    id: Optional[int] = None  # 리포트에 표시되는 번호 (1부터)
    size: str = ""  # 작음 / 보통 / 큼
    inflammation: str = ""  # 없음 / 약함 / 강함
    note: str = ""  # 개별 트러블 설명 (한 문장)


class Analysis(BaseModel):
    face_detected: bool = True
    score: int
    redness: str
    skin_type: str = ""
    summary: str = ""
    troubles: list[Trouble] = []
    care_tips: list[str] = []


class GeminiTrouble(BaseModel):
    type: str
    confidence: float
    area: str
    box_2d: list[int]  # Gemini 규약: [ymin, xmin, ymax, xmax], 0~1000


class GeminiAnalysis(BaseModel):
    face_detected: bool
    score: int
    redness: str
    skin_type: str
    summary: str
    troubles: list[GeminiTrouble]
    care_tips: list[str]


class LesionJudgement(BaseModel):
    """2단계: 잘라낸 트러블 사진 1장에 대한 Gemini 판정"""

    id: int
    is_acne: bool
    type: str  # 4개 유형 중 하나 (한국어)
    area: str
    size: str
    inflammation: str
    note: str


class GeminiLesionReport(BaseModel):
    face_detected: bool
    score: int
    redness: str
    skin_type: str
    summary: str
    care_tips: list[str]
    lesions: list[LesionJudgement]


class ChatTurn(BaseModel):
    role: Literal["user", "model"]
    text: str


class ChatIn(BaseModel):
    analysis: Optional[Analysis] = None
    history: list[ChatTurn] = []
    message: Optional[str] = None
    # 앱의 생활 기록 요약: recent_days(최근 7일 수면·스트레스·생리·식단·루틴 완료율),
    # avg_sleep_hours, routine_steps, routine_streak_days, trouble_patterns
    lifestyle: Optional[dict[str, Any]] = None


class ChatOut(BaseModel):
    reply: str
    tips: list[str]
    quick_replies: list[str]


# ------------------------------------------------------------------ 프롬프트

TYPES_KO = ", ".join(f'"{v}"' for v in skin_detector.CLASS_KO.values())

ANALYZE_SYSTEM = f"""당신은 피부 사진을 관찰해 스킨케어 참고 정보를 구조화하는 AI 분석기입니다.
의학적 진단이 아니라 '피부 상태 참고 리포트'를 작성합니다.

규칙:
- 사진에 사람의 얼굴이나 피부가 보이지 않으면 face_detected=false, 나머지는 빈 값/0 으로 둡니다.
- troubles: 눈에 보이는 개별 트러블만 기록합니다(최대 15개). type 은 다음 중 하나: {TYPES_KO}, "기타 트러블".
- confidence 는 0~1, area 는 "이마", "볼", "코", "턱", "입 주변", "눈가" 중 하나.
- box_2d 는 해당 트러블의 [ymin, xmin, ymax, xmax] 이며 이미지 크기 기준 0~1000 정규화 정수입니다.
- redness 는 "낮음", "보통", "높음" 중 하나.
- score 는 0~100 피부 컨디션 점수(높을수록 좋음).
- skin_type 은 "건성", "지성", "복합성", "중성", "민감성" 중 추정값.
- summary 는 2문장 이내 한국어 존댓말 요약.
- care_tips 는 3개의 짧은 홈케어 팁(각 20자 이내).
- 질병명 확진, 약 처방, 압출 권장은 하지 않습니다."""

LESION_SYSTEM = f"""당신은 피부 사진에서 탐지된 트러블을 하나씩 살펴보고 분류하는 스킨케어 참고용 AI 입니다. 의학적 진단이 아닙니다.

입력:
1) 얼굴 전체 사진 1장
2) 탐지 모델이 찾은 후보 트러블을 확대해 잘라낸 사진들. 각 사진 앞에 "#번호 (가로 x%, 세로 y%)" 로 번호와 전체 사진 내 위치가 표시됩니다.

각 후보(#번호)마다 lesions 에 하나씩 판정을 넣으세요 (번호를 빠뜨리지 마세요):
- is_acne: 실제 여드름/트러블이면 true. 모공, 점, 주근깨, 털, 각질, 머리카락, 그림자, 귀·입술·콧구멍 등 피부 트러블이 아니면 false.
- type: 다음 중 하나 — {", ".join(f'"{v}"' for v in skin_detector.CLASS_KO.values())}
  · 면포성(좁쌀): 붉은기 거의 없는 작은 흰/검은 점, 좁쌀 같은 오돌토돌함
  · 구진성: 고름 없이 붉고 볼록한 염증
  · 농포성: 가운데 노랗거나 흰 고름이 보이는 염증
  · 화농성(결절성): 크고 깊게 부어오른 붉은 덩어리
- area: 전체 사진을 보고 "이마", "볼", "코", "턱", "입 주변", "턱선", "관자놀이" 중 하나.
- size: "작음", "보통", "큼" / inflammation: "없음", "약함", "강함"
- note: 이 트러블의 특징과 관리 포인트를 한국어 한 문장(30자 이내)으로.

리포트 항목:
- face_detected: 얼굴/피부가 보이지 않으면 false.
- score: 0~100 피부 컨디션 점수(높을수록 좋음). 실제 여드름 수와 염증 정도를 반영.
- redness: "낮음", "보통", "높음" / skin_type: "건성", "지성", "복합성", "중성", "민감성" 중 추정.
- summary: 유형별 개수를 반영한 2문장 이내 한국어 존댓말 요약.
- care_tips: 3개의 짧은 홈케어 팁(각 20자 이내).
- 질병명 확진, 약 처방, 압출 권장 금지."""

MAX_LESION_CROPS = int(os.getenv("MAX_LESION_CROPS", "40"))

CHAT_SYSTEM = """당신은 'AskSkin AI'라는 친절한 스킨케어 상담사입니다.
사용자의 AI 피부 분석 결과(JSON)를 이미 알고 있으며, 이를 근거로 맞춤형 홈케어를 안내합니다.

여드름 유형 참고:
- 면포성(좁쌀) 여드름: 비염증성. 각질·피지 관리(저농도 BHA 등) 위주.
- 구진성 여드름: 붉고 단단한 염증성 초기 단계. 진정·자극 최소화.
- 농포성 여드름: 고름이 잡힌 염증성. 손대지 말고 하이드로콜로이드 패치 등으로 보호.
- 화농성(결절성) 여드름: 깊고 통증이 있는 염증. 홈케어로 한계가 있어 피부과 상담을 권장.

원칙:
- 한국어 존댓말, 따뜻하고 간결하게(3~5문장). 필요하면 이모지 1개 정도 사용.
- 의학적 진단·처방·전문의약품 추천 금지. 손으로 짜기 등 자극적 압출 권장 금지.
- 통증·고열·급격한 악화, 결절성 여드름, 2~3주 이상 지속 등은 피부과 전문의 상담을 권합니다.
- 성분은 일반 화장품 성분(시카, 판테놀, 나이아신아마이드, 살리실산 저농도 등) 위주로 안내합니다.
- tips: 답변과 관련된 실천 항목 0~4개(각 25자 이내). 필요 없으면 빈 배열.
- quick_replies: 사용자가 이어서 물어볼 만한 짧은 질문 2~3개(각 15자 이내).

첫 응답(사용자 메시지가 '상담 시작'일 때)은 분석 결과를 요약하고 1차 관리법(세안, 진정 보습, 생활 습관)을 선제적으로 제안합니다.

생활 기록 활용:
- 아래 [생활 기록]이 있으면 수면·스트레스·생리 주기·식단·루틴 실천을 피부 상태와 연결해 구체적으로 조언합니다.
  예) "최근 평균 수면이 5시간대라 피지·염증이 늘기 쉬워요", "저녁 루틴 완료율이 낮은 날이 많아요".
- trouble_patterns 는 사용자 본인의 기록에서 나온 경향입니다. 언급할 때는 '함께 나타난 경향'이라고 표현하고 원인이라고 단정하지 마세요.
  비교 횟수가 적으면 "기록이 더 쌓이면 정확해져요"라고 덧붙입니다.
- 생활 기록을 매 답변마다 반복하지 말고, 첫 응답이나 질문과 관련 있을 때만 1~2가지 핵심만 짚습니다.
- 생리 주기는 민감한 정보이므로 담백하게 다루고, 사용자가 먼저 묻지 않으면 자세히 파고들지 않습니다.
- [생활 기록]이 없으면 생활 습관 질문에 일반적인 조언을 하고, 앱의 '케어' 탭에서 기록하면 맞춤 조언이 가능하다고 안내할 수 있습니다.

[사용자 피부 분석 결과]
{analysis}

[생활 기록]
{lifestyle}"""

START_MESSAGE = "제 피부 분석 결과를 바탕으로 상담을 시작해 주세요."


# ------------------------------------------------------------------ 엔드포인트


@app.get("/health")
async def health():
    return {
        "ok": True,
        "detector": "roboflow" if skin_detector.enabled() else ("gemini" if client else "mock"),
        "llm": MODEL if client else None,
        "mock_chat": client is None,
        # 배포된 커밋 (Render 가 RENDER_GIT_COMMIT 으로 넣어 줌, 로컬 실행이면 "local")
        "commit": (os.getenv("RENDER_GIT_COMMIT") or "local")[:7],
    }


@app.post("/api/v1/analyze", response_model=Analysis)
async def analyze(file: UploadFile = File(...)):
    data = await file.read()
    if not data:
        raise HTTPException(400, "이미지가 비어 있어요.")
    if len(data) > MAX_UPLOAD:
        raise HTTPException(413, "이미지 용량이 너무 커요. (최대 8MB)")
    mime = file.content_type or "image/jpeg"

    if skin_detector.enabled():
        return await _analyze_roboflow(data, mime)
    if client is not None:
        return await _analyze_gemini_only(data, mime)
    return _mock_analysis()


def _jpeg(img, max_side: int = 0, quality: int = 88) -> bytes:
    if max_side and max(img.size) > max_side:
        img = img.copy()
        img.thumbnail((max_side, max_side))
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=quality)
    return buf.getvalue()


def _match_class(type_ko: str, fallback: str) -> str:
    t = type_ko or ""
    for key, cls in (("결절", "nodules"), ("화농", "nodules"), ("농포", "pustules"), ("구진", "papules"),
                     ("면포", "comedone"), ("좁쌀", "comedone")):
        if key in t:
            return cls
    return fallback


async def _analyze_roboflow(data: bytes, mime: str) -> Analysis:
    # 1단계: Roboflow 로 트러블 위치 탐지 (전체 + 타일)
    try:
        img = await asyncio.to_thread(skin_detector.load_image, data)
        dets = await asyncio.to_thread(skin_detector.detect, img)
    except Exception as e:  # noqa: BLE001
        log.exception("roboflow detect failed")
        raise HTTPException(502, f"피부 트러블 탐지 중 오류가 발생했어요: {e}") from e
    W, H = img.size

    def center(d):
        return ((d.box[0] + d.box[2]) / 2 / W, (d.box[1] + d.box[3]) / 2 / H)

    # 2단계: 트러블별로 잘라낸 사진을 Gemini 가 개별 판정 (오탐 제거 + 유형 분류)
    report: Optional[GeminiLesionReport] = None
    judged: dict[int, LesionJudgement] = {}
    targets = sorted(dets, key=lambda d: -d.confidence)[:MAX_LESION_CROPS]
    if client is not None:
        parts: list = [types.Part.from_bytes(data=_jpeg(img, 1280), mime_type="image/jpeg"), "[얼굴 전체 사진]"]
        for i, d in enumerate(targets, start=1):
            cx, cy = center(d)
            parts.append(f"#{i} (가로 {cx * 100:.0f}%, 세로 {cy * 100:.0f}%)")
            crop = await asyncio.to_thread(skin_detector.crop, img, d.box)
            parts.append(types.Part.from_bytes(data=_jpeg(crop, quality=90), mime_type="image/jpeg"))
        parts.append(f"후보 트러블 {len(targets)}개를 각각 판정하고 리포트를 JSON 으로 작성하세요.")
        try:
            resp = await _generate(
                model=MODEL,
                contents=parts,
                config=types.GenerateContentConfig(
                    system_instruction=LESION_SYSTEM,
                    response_mime_type="application/json",
                    response_schema=GeminiLesionReport,
                    temperature=0.1,
                ),
            )
            report = resp.parsed or GeminiLesionReport.model_validate_json(resp.text)
            judged = {j.id: j for j in report.lesions}
            log.info("gemini judged %d/%d lesions (not acne: %d)", len(judged), len(targets),
                     sum(1 for j in judged.values() if not j.is_acne))
        except Exception:  # noqa: BLE001
            log.exception("gemini lesion classification failed — 1차 추정 유형으로 대체")

    troubles: list[Trouble] = []
    for i, d in enumerate(targets, start=1):
        j = judged.get(i)
        if j is not None and not j.is_acne:
            continue  # 오탐 제거
        cls = _match_class(j.type, d.cls) if j else d.cls
        cx, cy = center(d)
        troubles.append(
            Trouble(
                type=skin_detector.CLASS_KO[cls],
                confidence=round(d.confidence, 3),
                area=(j.area if j and j.area else skin_detector.area_of(cx, cy)),
                bbox=skin_detector.normalized(d.box, W, H),
                size=j.size if j else "",
                inflammation=j.inflammation if j else "",
                note=j.note if j else "",
            )
        )
    # 위에서 아래, 왼쪽에서 오른쪽 순으로 번호 매기기
    troubles.sort(key=lambda t: (round(t.bbox[1] / 120), t.bbox[0]))
    for n, t in enumerate(troubles, start=1):
        t.id = n
    counts = Counter(skin_detector.KO_TO_CLASS.get(t.type, "papules") for t in troubles)
    log.info("final troubles: %s", dict(counts))

    if report is not None:
        return Analysis(
            face_detected=report.face_detected or bool(troubles),
            score=max(0, min(100, report.score)),
            redness=report.redness,
            skin_type=report.skin_type,
            summary=report.summary,
            troubles=troubles,
            care_tips=report.care_tips[:4],
        )
    return _rule_based_report(troubles, counts)


def _rule_based_report(troubles: list[Trouble], counts: Counter) -> Analysis:
    """Gemini 없이 탐지 결과만으로 점수·요약·관리법 생성"""
    weights = {"comedone": 2, "papules": 4, "pustules": 5, "nodules": 9}
    penalty = sum(weights.get(c, 3) * n for c, n in counts.items())
    score = max(20, min(98, 96 - penalty))
    inflam = counts["papules"] + counts["pustules"] + counts["nodules"]
    redness = "높음" if inflam >= 5 or counts["nodules"] else ("보통" if inflam >= 2 else "낮음")

    if not troubles:
        summary = "눈에 띄는 여드름이 탐지되지 않았어요. 지금처럼 순한 세안과 보습, 자외선 차단을 꾸준히 유지해 주세요."
    else:
        parts = [f"{skin_detector.CLASS_KO[c]} {n}개" for c, n in counts.most_common() if c in skin_detector.CLASS_KO]
        summary = f"{', '.join(parts)}가 탐지되었어요. " + (
            "깊은 결절성 트러블이 있어 피부과 상담을 함께 권해드려요."
            if counts["nodules"]
            else "염증성 트러블은 손대지 말고 진정·보습에 집중해 주세요."
            if inflam
            else "각질과 피지 관리를 꾸준히 해 주세요."
        )

    tips: list[str] = []
    if counts["comedone"]:
        tips.append("저농도 BHA로 각질·피지 관리")
    if counts["papules"] or counts["pustules"]:
        tips.append("트러블 부위 손대지 않기")
    if counts["pustules"]:
        tips.append("하이드로콜로이드 패치로 보호")
    if counts["nodules"]:
        tips.append("피부과 전문의 상담 권장")
    for t in ["저자극 수분 크림 사용", "과도한 세안 피하기", "자외선 차단제 꼭 바르기"]:
        if len(tips) >= 3:
            break
        tips.append(t)

    return Analysis(
        score=score,
        redness=redness,
        skin_type="",
        summary=summary,
        troubles=troubles,
        care_tips=tips[:4],
    )


async def _analyze_gemini_only(data: bytes, mime: str) -> Analysis:
    try:
        resp = await _generate(
            model=MODEL,
            contents=[
                types.Part.from_bytes(data=data, mime_type=mime),
                "이 사진의 피부 상태를 분석해 JSON 으로 반환하세요.",
            ],
            config=types.GenerateContentConfig(
                system_instruction=ANALYZE_SYSTEM,
                response_mime_type="application/json",
                response_schema=GeminiAnalysis,
                temperature=0.2,
            ),
        )
        g: GeminiAnalysis = resp.parsed or GeminiAnalysis.model_validate_json(resp.text)
    except Exception as e:  # noqa: BLE001
        raise _ai_error("AI 분석 중 오류가 발생했어요", e) from e

    troubles = []
    for t in g.troubles:
        bbox = None
        if len(t.box_2d) == 4:
            ymin, xmin, ymax, xmax = t.box_2d
            bbox = [float(xmin), float(ymin), float(xmax), float(ymax)]
        troubles.append(Trouble(type=t.type, confidence=max(0.0, min(1.0, t.confidence)), area=t.area, bbox=bbox))
    return Analysis(
        face_detected=g.face_detected,
        score=max(0, min(100, g.score)),
        redness=g.redness,
        skin_type=g.skin_type,
        summary=g.summary,
        troubles=troubles,
        care_tips=g.care_tips[:4],
    )


@app.post("/api/v1/chat", response_model=ChatOut)
async def chat(body: ChatIn):
    if client is None:
        return _mock_chat(body)

    analysis_json = (
        json.dumps(body.analysis.model_dump(exclude={"troubles": {"__all__": {"bbox"}}}), ensure_ascii=False)
        if body.analysis
        else "(분석 결과 없음 — 일반 스킨케어 상담으로 진행하세요)"
    )
    lifestyle_json = (
        json.dumps(body.lifestyle, ensure_ascii=False)[:6000]  # 프롬프트 과대 방지
        if body.lifestyle
        else "(기록 없음)"
    )
    contents = [types.Content(role="user", parts=[types.Part.from_text(text=START_MESSAGE)])]
    for turn in body.history[-20:]:
        contents.append(types.Content(role=turn.role, parts=[types.Part.from_text(text=turn.text)]))
    if body.message:
        contents.append(types.Content(role="user", parts=[types.Part.from_text(text=body.message)]))

    try:
        resp = await _generate(
            model=MODEL,
            contents=contents,
            config=types.GenerateContentConfig(
                system_instruction=CHAT_SYSTEM.format(analysis=analysis_json, lifestyle=lifestyle_json),
                response_mime_type="application/json",
                response_schema=ChatOut,
                temperature=0.6,
            ),
        )
        out: ChatOut = resp.parsed or ChatOut.model_validate_json(resp.text)
    except Exception as e:  # noqa: BLE001
        raise _ai_error("AI 상담 중 오류가 발생했어요", e) from e
    return out


# ------------------------------------------------------------------ MOCK (키가 없을 때)


def _mock_analysis() -> Analysis:
    spots = [
        ("농포성 여드름", "볼", 340, 560),
        ("구진성 여드름", "볼", 660, 600),
        ("면포성(좁쌀) 여드름", "이마", 450, 260),
        ("면포성(좁쌀) 여드름", "이마", 560, 240),
        ("화농성(결절성) 여드름", "턱", 520, 780),
    ]
    picked = random.sample(spots, k=random.randint(3, 5))
    return Analysis(
        score=random.randint(55, 80),
        redness=random.choice(["보통", "높음"]),
        skin_type="복합성",
        summary=f"(MOCK) 트러블 {len(picked)}개가 관찰돼요. 자극을 줄이고 진정·보습에 집중해 주세요.",
        troubles=[
            Trouble(type=t, confidence=round(random.uniform(0.7, 0.95), 2), area=a, bbox=[x - 25, y - 25, x + 25, y + 25])
            for t, a, x, y in picked
        ],
        care_tips=["저자극 수분 크림 사용", "과도한 세안 피하기", "자외선 차단제 꼭 바르기"],
    )


def _mock_chat(body: ChatIn) -> ChatOut:
    if not body.message:
        a = body.analysis
        if a and a.troubles:
            c = Counter(t.type for t in a.troubles)
            found = ", ".join(f"{k} {v}개" for k, v in c.most_common())
            reply = f"(MOCK) 분석 결과 {found}가 확인되었어요. 자극을 줄이고 수분을 충분히 공급하는 순한 스킨케어를 추천드려요. 🌿"
        else:
            reply = "(MOCK) 눈에 띄는 여드름은 탐지되지 않았어요. 순한 세안과 보습, 자외선 차단을 꾸준히 해 주세요. 🌿"
        ls = body.lifestyle or {}
        if ls.get("trouble_patterns"):
            reply += f"\n\n기록을 보니 {str(ls['trouble_patterns'][0]).split(' (분석')[0]}"
        elif ls.get("avg_sleep_hours") is not None:
            reply += f"\n\n최근 평균 수면은 {ls['avg_sleep_hours']}시간이에요."
        return ChatOut(
            reply=reply,
            tips=(a.care_tips if a and a.care_tips else ["저자극 수분 크림 사용", "과도한 세안 피하기", "자외선 차단제 꼭 바르기"]),
            quick_replies=["진정 성분 추천해줘", "패치 붙여도 될까?", "피부과 내원 기준 알려줘"],
        )
    return ChatOut(
        reply="(MOCK) GEMINI_API_KEY 를 설정하면 실제 AI 답변을 받을 수 있어요.",
        tips=[],
        quick_replies=["진정 성분 추천해줘", "피부과 내원 기준 알려줘"],
    )
