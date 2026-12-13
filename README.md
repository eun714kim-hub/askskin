# AskSkin — AI 피부 분석 & 스킨케어 상담 앱

얼굴 사진 한 장으로 여드름(트러블)을 찾아 유형별로 분석하고, 결과에 맞는 성분·제품 추천과 AI 상담,
매일의 스킨케어 루틴·생활 기록 관리까지 한 앱에서 할 수 있는 피부 관리 앱입니다.

> ⚠️ 본 앱의 결과는 의학적 진단이 아닙니다. 통증·결절성 여드름·급격한 악화가 있으면 피부과 전문의와 상담하세요.

| 구분 | 기술 |
| --- | --- |
| 앱 | Flutter (Dart), Riverpod, shared_preferences, flutter_local_notifications, url_launcher |
| 서버 | Python FastAPI, Uvicorn |
| AI | Roboflow 워크플로(여드름 위치 탐지) + Google Gemini(트러블 유형 판정·요약·상담) |

```
app1/
├── askskin/        # Flutter 앱
├── server/         # FastAPI AI 서버 (main.py, skin_detector.py)
└── render.yaml     # Render 클라우드 배포 설정 (선택)
```

---

## 핵심 기능

### 1. 피부 촬영
- 얼굴 가이드에 맞춰 촬영(약 30cm), 실시간 밝기 확인 후 어두우면 재촬영 권장
- 갤러리 사진으로도 분석 가능

### 2. AI 피부 분석 (2단계)
1. **Roboflow** 탐지 모델이 사진 전체 + 2×2 확대 타일에서 트러블 위치를 찾고
2. **Gemini** 가 트러블마다 잘라낸 사진을 하나씩 다시 보고 오탐을 걸러 유형을 분류합니다.

- 유형: 면포성(좁쌀) · 구진성 · 농포성 · 화농성(결절성) 여드름
- 결과: 피부 컨디션 점수(0~100), 붉은기(낮음/보통/높음), 피부 타입 추정, 요약, 관리법

### 3. 피부 리포트
- 사진 위에 트러블별 색상 박스·번호 표시 → 누르면 확대 사진, 크기, 염증 정도, 설명
- 유형별 필터, 트러블별 분석 목록 접기/펼치기

### 4. 맞춤 성분·제품 추천
- 트러블 유형·붉은기·피부 타입으로 **지금 필요한 성분**과 추천 이유를 보여 줌 (효과·주의점 포함)
- 지금 **조심할 성분** 안내 (예: 민감 피부의 AHA)
- 클렌저·토너·세럼·크림·스팟 케어·선크림별 추천 제품 → **올리브영 / 구글 쇼핑 검색**으로 연결
- 붉거나 민감한 피부에는 고농도 각질 제거 제품 제외, 결절성·염증이 많으면 피부과 진료 권유
- 앱에 내장된 큐레이션 목록(`askskin/lib/data/skincare_catalog.dart`)과 규칙으로 기기에서 계산합니다.
  광고·제휴가 아니며, 실시간 가격·재고가 아닌 판매처 검색 결과로 연결합니다.

### 5. AI 피부 상담 챗봇
- 최근 진단 결과 + 생활 기록·루틴·트러블 패턴을 참고한 맞춤 답변 (Gemini)
- 추천 관리법 카드, 추천 질문 버튼

### 6. 데일리 케어 — 루틴
- 루틴 직접 만들기: 이름 · **알림 시간** · 상세 단계
- 루틴별 매일 알림 켜기/끄기, 오늘의 체크리스트(체크 즉시 저장, 자정에 새로 시작), 🔥 연속 완료 일수

### 7. 데일리 케어 — 생활 기록 & 트러블 패턴
- 수면 · 스트레스(1~5) · 생리 · 식단 태그를 최근 7일 중 날짜를 골라 기록 (자동 저장)
- 피부 분석과 그날·전날·전전날 생활 기록을 묶어 "요인이 있던 날 vs 없던 날"의 트러블 수를 비교
  (예: *수면 6시간 미만일 때 트러블이 평균 2.8개 많았어요*)

### 8. 피부 히스토리 · 설정
- 점수 변화 그래프, 이전 대비 ▲▼, 밀어서/선택/전체 삭제
- 서버 주소 설정, **데모 모드**(서버 없이 샘플 분석·답변으로 체험)

---

## 필요한 환경

| 항목 | 버전 / 비고 |
| --- | --- |
| Flutter SDK | 3.50 이상 (Dart `^3.14.0`) |
| Android | Android Studio + 에뮬레이터 또는 실기기 (Android 13+ 는 알림 권한 요청) |
| Python | 3.13 (서버, 3.11 이상 권장) |
| Gemini API 키 | [Google AI Studio](https://aistudio.google.com/apikey) 에서 발급 |
| Roboflow API 키 | [Roboflow](https://app.roboflow.com) 계정의 API Key |

### 사용하는 AI 모델

| 역할 | 모델 / 서비스 | 환경변수 |
| --- | --- | --- |
| 트러블 위치 탐지 (1단계) | Roboflow 워크플로 `general-segmentation-api` (워크스페이스 `s-workspace-6agpb`) — 텍스트 프롬프트(pimple, acne, whitehead …) 기반 분할 모델 | `ROBOFLOW_*` |
| 유형 판정·요약·상담 (2단계, 챗봇) | Google Gemini `gemini-3.5-flash-lite` | `GEMINI_*` |

키가 없을 때의 동작:
- `ROBOFLOW_API_KEY` 없음 → Gemini 단독 분석, 둘 다 없으면 샘플(MOCK) 분석
- `GEMINI_API_KEY` 없음 → 요약·관리법은 규칙 기반, 챗봇은 샘플 답변

### 서버 환경변수 (`server/.env`)

`server/.env.example` 을 복사해 `server/.env` 를 만들고 키를 넣습니다. **`.env` 는 git 에 올라가지 않으며, 키를 앱 코드에 넣지 마세요.**

```env
GEMINI_API_KEY=발급받은_키
GEMINI_MODEL=gemini-3.5-flash-lite

ROBOFLOW_API_KEY=발급받은_키
ROBOFLOW_WORKSPACE=s-workspace-6agpb
ROBOFLOW_WORKFLOW=general-segmentation-api
```

선택 항목(기본값 있음):

| 변수 | 기본값 | 설명 |
| --- | --- | --- |
| `ROBOFLOW_API_URL` | `https://serverless.roboflow.com` | Roboflow 서버 주소 |
| `ROBOFLOW_MIN_CONFIDENCE` | `0.3` | 이 값 미만 탐지는 버림 |
| `ROBOFLOW_TILE_GRID` | `2` | 작은 트러블용 타일 분할 수 (0이면 끔) |
| `ROBOFLOW_PROMPTS` | 내장 목록 | 탐지 프롬프트 → 1차 유형 매핑 (JSON) |
| `MAX_LESION_CROPS` | `40` | Gemini 가 개별 판정할 최대 트러블 수 |
| `GEMINI_RETRIES` | `2` | Gemini 가 일시적으로 붐빌 때(500·502·503·504) 자동 재시도 횟수 (1초, 2초 간격) |

---

## 실행 방법

### 1) 서버 실행 (로컬)

```bash
cd server
python -m venv .venv
# Windows
.venv\Scripts\activate
# macOS / Linux
source .venv/bin/activate

pip install -r requirements.txt
copy .env.example .env      # macOS/Linux: cp .env.example .env  → 키 입력

uvicorn main:app --host 0.0.0.0 --port 8000
```

확인: 브라우저에서 `http://localhost:8000/health` →
`{"ok":true,"detector":"roboflow","llm":"gemini-3.5-flash-lite","mock_chat":false,"commit":"local"}`
(`commit` 은 Render 에서는 배포된 커밋 7자리, 로컬 실행이면 `local`)

| API | 설명 |
| --- | --- |
| `GET /health` | 서버·모델 연결 상태 |
| `POST /api/v1/analyze` | 피부 사진(multipart `file`) → 분석 결과 JSON |
| `POST /api/v1/chat` | 분석 결과·대화 기록·생활 기록 → 상담 답변 |

### 2) 앱 실행

```bash
cd askskin
flutter pub get
flutter run            # 연결된 에뮬레이터/기기에서 실행
```

> 패키지(알림, url_launcher 등)나 Android 설정을 바꾼 뒤에는 핫 리로드가 아니라 **앱을 종료하고 `flutter run` 을 다시** 실행하세요.

### 3) 앱에서 서버 주소 설정

앱은 처음 설치하면 **데모 모드**(서버 없이 샘플 결과)로 동작합니다.
실제 AI 를 쓰려면 **설정** 탭 → *AI 서버 주소* 입력 후 ✓ (데모 모드는 자동으로 꺼짐)

| 실행 환경 | 서버 주소 |
| --- | --- |
| Android 에뮬레이터 + 로컬 서버 | `http://10.0.2.2:8000` (기본값) |
| 실기기 + 로컬 서버 (같은 Wi-Fi) | `http://<PC의 IP>:8000` — Windows 는 `ipconfig` 의 IPv4 주소 |
| 클라우드 배포 | `https://<서비스 이름>.onrender.com` |

다시 서버 없이 화면만 보려면 설정에서 **데모 모드**를 켜세요.

실기기가 서버에 연결되지 않으면: PC와 같은 Wi-Fi 인지, Windows 방화벽이 8000 포트를 막고 있지 않은지 확인하세요.

### 4) 실기기 무선 설치 (선택)

휴대폰 *개발자 옵션 → 무선 디버깅* 을 켜고:

```bash
adb pair <IP>:<페어링 포트>      # 처음 한 번, 페어링 코드 입력
adb connect <IP>:<포트>
flutter run -d <IP>:<포트>
```

### 5) 클라우드 배포 (선택, Render)

PC 를 꺼도 앱을 쓸 수 있도록 서버를 Render 에 올립니다.

1. **GitHub 에 올리기** — 저장소(비공개 권장)에 push. `.env`(API 키), `.venv`, `tools/`, 빌드 파일은 `.gitignore` 로 제외됩니다.
2. **Render 가입** — https://render.com 에서 GitHub 계정으로 가입.
3. **Blueprint 생성** — Dashboard → **New → Blueprint** → 저장소 선택. `render.yaml` 을 읽어 `askskin-api` 웹 서비스(`server/Dockerfile`)가 만들어집니다.
4. **API 키 입력** — 생성 화면에서 `GEMINI_API_KEY`, `ROBOFLOW_API_KEY` 입력 (키는 저장소가 아닌 Render 에만 저장).
5. **배포 확인** — 빌드(5~10분) 후 `https://askskin-api-xxxx.onrender.com/health` 에서 `{"ok":true,...}` 가 나오면 성공.
6. **앱 설정** — 설정 탭의 AI 서버 주소에 위 주소를 넣고 ✓.

- 무료 등급은 15분간 요청이 없으면 잠들어 첫 요청에 30초~1분이 걸립니다. 앱은 켜질 때 서버를 미리 깨우고 응답을 최대 120초까지 기다립니다.
- 이후 GitHub 에 push 하면 Render 가 자동으로 다시 배포합니다.
- 서버 주소를 아는 사람은 누구나 API 를 호출할 수 있어 키 사용량이 생기니 주소를 공개하지 마세요.

---

## 테스트

```bash
cd askskin
flutter analyze
flutter test
```

루틴·생활 기록 저장, 루틴 알림 시간 변경, 트러블 패턴 분석, 성분·제품 추천 규칙, 리포트 접기/펼치기 등을 테스트합니다.

## 주의 사항

- 분석·추천은 참고용이며 의학적 진단·처방을 대신하지 않습니다.
- 제품 정보(성분·판매 여부·가격)는 바뀔 수 있으니 판매처에서 확인하고, 새 제품은 패치 테스트 후 사용하세요.
- 진단 사진과 기록은 앱(기기) 안에 저장됩니다. 분석할 때 사진이 서버를 거쳐 Roboflow·Google Gemini API 로 전송되며,
  서버는 사진을 따로 저장하지 않습니다(처리용 임시 파일은 바로 삭제).
