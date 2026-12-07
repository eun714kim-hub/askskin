# AskSkin AI 서버 (FastAPI) — Render / 기타 Docker 호스팅용
FROM python:3.13-slim

# inference-sdk 가 의존하는 opencv-python 실행에 필요한 시스템 라이브러리
RUN apt-get update \
    && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY main.py skin_detector.py ./

# Render 는 PORT 환경변수로 포트를 지정합니다 (로컬 기본값 8000)
EXPOSE 8000
CMD ["sh", "-c", "uvicorn main:app --host 0.0.0.0 --port ${PORT:-8000}"]
