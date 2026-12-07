"""Roboflow 워크플로 기반 여드름 탐지 (1단계: 위치 찾기).

워크플로 응답 형태 (확인됨):
    [{"annotated_image": "<base64>", "predictions": {"image": {...}, "predictions": [ ... ]}}]
개별 예측 (확인됨): {"x", "y"(중심), "width", "height", "confidence", "class", "class_id", "rle_mask", ...}

이 워크플로는 텍스트 프롬프트 기반(open-vocabulary) 분할 모델입니다.
- "comedone/papules/pustules/nodules" 같은 의학 용어로는 거의 탐지되지 않아(실측 0개) 일상 영어 프롬프트를 씁니다.
- 작은 여드름을 놓치지 않도록 사진 전체 + 2x2 타일(2배 확대)을 병렬로 탐지한 뒤 겹치는 박스를 합칩니다.
  (샘플 사진 실측: 전체 1회 21개 → 전체+타일 33개, 약 2.5초)
- 여기서 정한 유형은 '1차 추정'이고, 2단계에서 Gemini 가 잘라낸 사진을 보고 최종 분류합니다.
"""

from __future__ import annotations

import io
import json
import logging
import os
import tempfile
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field

from PIL import Image, ImageOps

log = logging.getLogger("askskin.detector")

API_URL = os.getenv("ROBOFLOW_API_URL", "https://serverless.roboflow.com")
API_KEY = os.getenv("ROBOFLOW_API_KEY")
WORKSPACE = os.getenv("ROBOFLOW_WORKSPACE", "s-workspace-6agpb")
WORKFLOW = os.getenv("ROBOFLOW_WORKFLOW", "general-segmentation-api")
MIN_CONFIDENCE = float(os.getenv("ROBOFLOW_MIN_CONFIDENCE", "0.3"))
TILE_GRID = int(os.getenv("ROBOFLOW_TILE_GRID", "2"))  # 0 이면 타일 탐지 안 함
TILE_SCALE = 2.0
TILE_OVERLAP = 0.15
MAX_BOX = 0.15  # 이미지 대비 최대 박스 크기 (그 이상은 얼굴 전체 등 오탐)

# 프롬프트 → 1차 추정 유형
DEFAULT_PROMPTS = {
    "pimple": "papules",
    "acne": "papules",
    "red spot": "papules",
    "red bump": "papules",
    "blemish": "papules",
    "pustule": "pustules",
    "whitehead": "comedone",
    "blackhead": "comedone",
}
PROMPTS: dict[str, str] = {
    k.strip().lower(): v for k, v in json.loads(os.getenv("ROBOFLOW_PROMPTS") or json.dumps(DEFAULT_PROMPTS)).items()
}
CLASSES = ", ".join(PROMPTS)

CLASS_KO = {
    "comedone": "면포성(좁쌀) 여드름",
    "papules": "구진성 여드름",
    "pustules": "농포성 여드름",
    "nodules": "화농성(결절성) 여드름",
}
KO_TO_CLASS = {v: k for k, v in CLASS_KO.items()}

_client = None


def enabled() -> bool:
    return bool(API_KEY)


def _get_client():
    global _client
    if _client is None:
        from inference_sdk import InferenceConfiguration, InferenceHTTPClient

        _client = InferenceHTTPClient(api_url=API_URL, api_key=API_KEY).configure(
            InferenceConfiguration(api_key_transport="header")
        )
    return _client


@dataclass
class Detection:
    cls: str  # comedone / papules / pustules / nodules
    confidence: float
    box: tuple[float, float, float, float]  # 원본 픽셀 좌표 x1, y1, x2, y2
    prompt: str = ""
    note: str = ""
    extra: dict = field(default_factory=dict)

    @property
    def label(self) -> str:
        return CLASS_KO.get(self.cls, "기타 트러블")


def area_of(cx: float, cy: float) -> str:
    """얼굴 정면 사진 기준의 대략적인 부위 추정 (정규화 0~1 좌표)."""
    if cy < 0.36:
        return "이마"
    if cy > 0.74:
        return "턱"
    if 0.38 < cx < 0.62:
        return "코" if cy < 0.6 else "입 주변"
    return "볼"


def load_image(image_bytes: bytes) -> Image.Image:
    return ImageOps.exif_transpose(Image.open(io.BytesIO(image_bytes))).convert("RGB")


def _run(img: Image.Image) -> list[dict]:
    with tempfile.NamedTemporaryFile(suffix=".jpg", delete=False) as f:
        img.save(f, format="JPEG", quality=92)
        path = f.name
    try:
        result = _get_client().run_workflow(
            workspace_name=WORKSPACE,
            workflow_id=WORKFLOW,
            images={"image": path},
            parameters={"classes": CLASSES},
            use_cache=True,
        )
    finally:
        try:
            os.unlink(path)
        except OSError:
            pass
    first = result[0] if isinstance(result, list) and result else (result or {})
    block = first.get("predictions", {})
    return block.get("predictions", []) if isinstance(block, dict) else (block or [])


def _box(p: dict) -> tuple[float, float, float, float] | None:
    if all(k in p for k in ("x", "y", "width", "height")):
        x, y, w, h = (float(p[k]) for k in ("x", "y", "width", "height"))
        return x - w / 2, y - h / 2, x + w / 2, y + h / 2
    pts = p.get("points") or []
    if pts:
        xs = [float(q["x"]) for q in pts]
        ys = [float(q["y"]) for q in pts]
        return min(xs), min(ys), max(xs), max(ys)
    return None


def _overlap(a, b) -> float:
    """IoU 와 '작은 박스가 큰 박스에 포함된 정도' 중 큰 값"""
    ix = max(0.0, min(a[2], b[2]) - max(a[0], b[0]))
    iy = max(0.0, min(a[3], b[3]) - max(a[1], b[1]))
    inter = ix * iy
    sa = (a[2] - a[0]) * (a[3] - a[1])
    sb = (b[2] - b[0]) * (b[3] - b[1])
    if inter <= 0:
        return 0.0
    return max(inter / (sa + sb - inter), 0.75 * inter / min(sa, sb))


def detect(img: Image.Image) -> list[Detection]:
    """동기 함수 — FastAPI 에서는 asyncio.to_thread 로 호출합니다."""
    W, H = img.size
    jobs: list[tuple[Image.Image, float, float, float]] = [(img, 0.0, 0.0, 1.0)]
    if TILE_GRID >= 2:
        tw, th = W / TILE_GRID, H / TILE_GRID
        for gy in range(TILE_GRID):
            for gx in range(TILE_GRID):
                x0 = max(0, int(gx * tw - tw * TILE_OVERLAP))
                y0 = max(0, int(gy * th - th * TILE_OVERLAP))
                x1 = min(W, int((gx + 1) * tw + tw * TILE_OVERLAP))
                y1 = min(H, int((gy + 1) * th + th * TILE_OVERLAP))
                tile = img.crop((x0, y0, x1, y1)).resize(
                    (int((x1 - x0) * TILE_SCALE), int((y1 - y0) * TILE_SCALE)), Image.LANCZOS
                )
                jobs.append((tile, x0, y0, TILE_SCALE))

    def work(job):
        tile, x0, y0, sc = job
        out = []
        for p in _run(tile):
            b = _box(p)
            conf = float(p.get("confidence", 0))
            if b is None or conf < MIN_CONFIDENCE:
                continue
            box = (b[0] / sc + x0, b[1] / sc + y0, b[2] / sc + x0, b[3] / sc + y0)
            if max((box[2] - box[0]) / W, (box[3] - box[1]) / H) > MAX_BOX:
                continue
            prompt = str(p.get("class", "")).strip().lower()
            out.append(Detection(cls=PROMPTS.get(prompt, "papules"), confidence=conf, box=box, prompt=prompt))
        return out

    with ThreadPoolExecutor(max_workers=len(jobs)) as ex:
        raw = [d for r in ex.map(work, jobs) for d in r]

    kept: list[Detection] = []
    for d in sorted(raw, key=lambda d: -d.confidence):
        if all(_overlap(d.box, k.box) < 0.35 for k in kept):
            kept.append(d)
    log.info("roboflow raw %d → merged %d (jobs=%d)", len(raw), len(kept), len(jobs))
    return kept


def crop(img: Image.Image, box, size: int = 160) -> Image.Image:
    """트러블 주변을 여유 있게 잘라낸 정사각형 확대 이미지 (2단계 분류용)"""
    W, H = img.size
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    side = max(box[2] - box[0], box[3] - box[1]) * 2.6
    side = max(side, min(W, H) * 0.06, 40)
    x0, y0 = max(0, cx - side / 2), max(0, cy - side / 2)
    x1, y1 = min(W, cx + side / 2), min(H, cy + side / 2)
    return img.crop((int(x0), int(y0), int(x1), int(y1))).resize((size, size), Image.LANCZOS)


def normalized(box, W: int, H: int) -> list[float]:
    return [
        round(max(0.0, min(1000.0, box[0] / W * 1000)), 1),
        round(max(0.0, min(1000.0, box[1] / H * 1000)), 1),
        round(max(0.0, min(1000.0, box[2] / W * 1000)), 1),
        round(max(0.0, min(1000.0, box[3] / H * 1000)), 1),
    ]
