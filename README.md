# AskSkin — AI 피부 분석 & 스킨케어 상담 앱

```
askskin/      Flutter 앱 (Android / iOS)
server/       FastAPI 백엔드 (/api/v1/analyze, /api/v1/chat)
              1단계 Roboflow 여드름 위치 탐지 → 2단계 Gemini 트러블별 분류·리포트
render.yaml   Render 배포 설정 (Blueprint)
```

## 앱 실행
```bash
cd askskin
flutter pub get
flutter run
```
처음에는 **데모 모드**(서버 없이 샘플 결과)로 동작합니다. **설정 탭 → AI 서버 주소** 입력 후 ✓ (데모 모드 자동 해제).
- 클라우드(Render): `https://askskin-api-xxxx.onrender.com`
- Android 에뮬레이터 + 로컬 서버: `http://10.0.2.2:8000`
- 실기기 + 로컬 서버: `http://<PC의 IP>:8000` (같은 Wi-Fi)

## 로컬 서버 실행
```bash
cd server
python -m venv .venv && .venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env   # GEMINI_API_KEY, ROBOFLOW_API_KEY 입력
uvicorn main:app --host 0.0.0.0 --port 8000
```
`GET /health` 로 상태 확인. 키가 없으면 해당 기능은 규칙 기반/MOCK 응답으로 대체됩니다.

## 클라우드 배포 (Render, 무료)
PC 를 꺼도 앱을 쓸 수 있도록 서버를 Render 에 올립니다. (`server/Dockerfile` + `render.yaml`)

1. **GitHub 에 올리기** — 이 폴더를 GitHub 저장소(비공개 권장)로 push 합니다.
   `.env`(API 키), `.venv`, `tools/`, 빌드 파일은 `.gitignore` 로 제외되어 올라가지 않습니다.
2. **Render 가입** — https://render.com 에서 GitHub 계정으로 가입합니다.
3. **Blueprint 생성** — Dashboard → **New → Blueprint** → 저장소 선택.
   `render.yaml` 을 읽어 `askskin-api` 웹 서비스가 만들어집니다.
4. **API 키 입력** — 생성 화면에서 `GEMINI_API_KEY`, `ROBOFLOW_API_KEY` 값을 입력합니다.
   (키는 코드/저장소에 넣지 않고 Render 에만 저장합니다)
5. **배포 확인** — 빌드(5~10분)가 끝나면 `https://askskin-api-xxxx.onrender.com/health` 에서
   `{"ok":true,"detector":"roboflow",...}` 가 나오면 성공.
6. **앱 설정** — 앱 설정 탭의 AI 서버 주소에 위 주소를 넣고 ✓.

참고
- 무료 등급은 15분간 요청이 없으면 잠들고, 다음 첫 요청에 30초~1분이 걸립니다.
  앱은 켜질 때 서버를 미리 깨우고, 응답을 최대 120초까지 기다립니다.
- 이후 GitHub 에 push 하면 Render 가 자동으로 다시 배포합니다.
- 서버 주소를 아는 사람은 누구나 API 를 호출할 수 있으니(키 사용량 발생) 주소를 공유하지 마세요.

## 화면 구성
홈 → 피부 촬영(얼굴 가이드·밝기 감지) → 분석 중 → 피부 리포트(번호 상자·유형 필터·트러블별 상세) → AI 상담 / 기록(점수 추이·삭제) / 설정

> 본 결과는 의학적 진단이 아닙니다. 정확한 치료는 피부과 전문의와 상담하세요.
