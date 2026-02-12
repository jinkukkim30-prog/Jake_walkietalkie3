# 워키토키형 보이스 메신저 (WalkieTalkie PTT) — Vercel + Firebase + Flutter 템플릿

이 저장소는 “무전기처럼 **누르고 말하면(Push-to-Talk)** 상대방 스피커로 재생되는” 보이스 메신저를 빠르게 시작할 수 있는 **MVP 템플릿**입니다.

- **Web(초대/랜딩)**: Next.js (Vercel 호스팅) ✅ ← *Vercel에서 배포되는 부분*
- **Mobile 앱**: Flutter (iOS/Android)
- **인증**: Firebase Authentication (Phone OTP)
- **친구목록**: 연락처 기반 매칭 (전화번호 해시)
- **실시간 음성**: WebRTC (flutter_webrtc)
- **그룹**: 멀티 선택 → 그룹 생성, 오너 권한/멤버 개인 설정 분리
- **알림**: FCM(초대/호출 알림) 골격 포함
- **백엔드**: Firebase Cloud Functions + Firestore

> ⚠️ 참고
> - Vercel은 **모바일 앱(iOS/Android) 자체를 호스팅**하는 플랫폼이 아닙니다.  
>   대신 이 저장소의 **루트 Next.js 웹**이 “초대 링크(설치 랜딩)” 역할을 하며, 모바일 앱은 앱스토어/플레이스토어로 배포합니다.
> - Firebase Dynamic Links는 종료(2025-08-25)되었으므로, 초대 URL은 **웹 랜딩 + 스토어 링크 + 딥링크(커스텀 스킴/Universal Links/App Links)** 방식으로 설계했습니다.
> - Firebase Phone Auth는 환경/국가/쿼터에 따라 **SMS 비용이 발생할 수** 있으니 Firebase Pricing을 꼭 확인하세요.

---

## 폴더 구조

- `app/`, `lib/`, `public/` : **Vercel에서 호스팅되는 Next.js 초대 랜딩**
- `apps/mobile_flutter/` : Flutter 모바일 앱
- `functions/` : Firebase Cloud Functions (연락처 매칭, FCM 알림 등)
- `firebase/` : Firestore rules/indexes (+ Firebase hosting 예시 폴더 포함)
- `docs/` : PRD / Architecture / 보안·프라이버시

---

## 1) Vercel 배포 (초대 랜딩)

### A. GitHub에 올리기
1. 이 레포를 GitHub에 push
2. Vercel에서 “Import Project”로 연결

### B. Vercel 환경변수(권장)
Vercel 프로젝트 Settings → Environment Variables에 아래를 추가하세요.

**필수(권장)**
- `NEXT_PUBLIC_APP_NAME` = `워키토키`
- `NEXT_PUBLIC_APP_SCHEME` = `walkietalkie` (모바일 딥링크 스킴)
- `NEXT_PUBLIC_ANDROID_STORE_URL` = `https://play.google.com/store/apps/details?id=...`
- `NEXT_PUBLIC_IOS_STORE_URL` = `https://apps.apple.com/app/id...`

**선택(초대 토큰 → Firestore에서 그룹 정보 보여주기)**
- `FIREBASE_PROJECT_ID`
- `FIREBASE_CLIENT_EMAIL`
- `FIREBASE_PRIVATE_KEY`  (\n 포함 형태로 넣어야 함)

> 위 선택 env가 없으면 `/invite/[token]` 페이지는 “딥링크/설치 버튼”만 제공하고,
> Firestore에서 그룹 이름 같은 정보 조회는 생략됩니다.

### C. 동작 확인
- `/` : 설치 랜딩
- `/invite/demo-token` : 초대 링크 예시(딥링크 시도 + 스토어 버튼)

---

## 2) 모바일 앱(Flutter) 설정

모바일 앱에서 초대 링크에 사용할 랜딩 URL을 **Vercel 도메인으로** 지정하세요.

- 파일: `apps/mobile_flutter/lib/config/app_config.dart`
- 값: `inviteLandingUrl`

```dart
static const String inviteLandingUrl = 'https://YOUR_VERCEL_DOMAIN/';
```

---

## 3) Firebase 배포(Functions/Rules)

### A. Firebase 프로젝트 준비
- Auth → Phone 로그인 활성화
- Firestore 활성화
- Cloud Functions 활성화
- FCM 설정(앱 등록)

### B. 배포
```bash
# functions
cd functions
npm i
npm run build
firebase deploy --only functions

# firestore rules / indexes
firebase deploy --only firestore:rules,firestore:indexes
```

---

## 문서
- PRD: `docs/PRD.md`
- 아키텍처: `docs/ARCHITECTURE.md`
- 보안/프라이버시: `docs/SECURITY_PRIVACY.md`
- Vercel 배포: `docs/VERCEL_DEPLOY.md`
