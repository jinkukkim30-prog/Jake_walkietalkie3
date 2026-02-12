# Vercel Hosting Guide (Next.js Invite Landing)

이 저장소는 **루트가 Next.js 웹 앱**입니다. (초대/설치 랜딩 페이지)

Vercel은 이 루트 Next.js를 자동으로 감지해서 빌드/배포합니다.
Flutter 모바일 앱과 Firebase Functions는 Vercel에서 빌드 대상이 아니며,
각각 **모바일 빌드 파이프라인 / Firebase CLI**로 배포합니다.

---

## 1) Vercel로 배포하기

### A. Import
1. GitHub에 이 레포를 push
2. Vercel → “Add New Project” → GitHub Import
3. Framework: Next.js 자동 감지 (대부분 설정 필요 없음)

### B. Environment Variables
Settings → Environment Variables에 아래를 설정하세요.

**(권장) 스토어/딥링크**
- `NEXT_PUBLIC_APP_NAME`
- `NEXT_PUBLIC_APP_SCHEME`
- `NEXT_PUBLIC_ANDROID_STORE_URL`
- `NEXT_PUBLIC_IOS_STORE_URL`

**(선택) Firestore에서 초대 정보 읽기**
- `FIREBASE_PROJECT_ID`
- `FIREBASE_CLIENT_EMAIL`
- `FIREBASE_PRIVATE_KEY`  (Vercel 입력 시 `\n` 포함 문자열로 설정)

---

## 2) 흔한 404/NOT_FOUND 원인과 해결

- 루트에 `package.json`이 없거나 Next.js가 감지되지 않음
- Root Directory를 잘못 설정함(모노레포에서 서브폴더를 루트로 착각)
- SPA 라우팅(Next.js App Router)은 자동 처리되지만, 정적 파일로 배포하면 rewrite가 필요

이 레포는 **Next.js**이므로, 정상적으로 Import되면 `/invite/...` 같은 라우팅도 404가 나지 않아야 합니다.

---

## 3) 모바일 앱에서 초대 URL 연결

Flutter 앱의 `AppConfig.inviteLandingUrl`을 Vercel 도메인으로 지정하세요.

예: `https://your-project.vercel.app/`

친구 초대 시 이 URL을 공유하고, 설치된 기기는 딥링크로 앱을 열도록 유도합니다.
