# High-level Architecture

## 1) 구성 요소

### Client (Flutter iOS/Android)
- Firebase Auth(Phone OTP)
- Contacts Sync (permission → normalize → hash)
- Friend List / Group UI
- WebRTC (audio only) + Speaker output
- Firestore signaling listener
- FCM token registration

### Firebase (Backend)
- Authentication (Phone)
- Firestore
  - users/{uid}
  - users/{uid}/contacts/{contactHash}
  - groups/{groupId}
  - groups/{groupId}/members/{uid}
  - calls/{callId} + calls/{callId}/signals/{signalId}
- Cloud Functions
  - onUserCreate: user profile + phoneHash 저장
  - syncContacts(Callable): contactHash 리스트 매칭 → contacts 서브컬렉션 업데이트
  - notifyCallInvite(Trigger): call/group 초대 푸시 알림
- Cloud Messaging (FCM)
- Invite Landing Page (Vercel/Next.js 권장, 또는 Firebase Hosting 대안)

## 2) 데이터 흐름

### A. 로그인
1) Client: Phone OTP sign-in
2) Auth trigger → Cloud Function: users/{uid} 생성 + phoneHash 저장

### B. 연락처 매칭
1) Client: 연락처 읽기 → E.164 정규화 → sha256 → contactHash
2) Client: syncContacts 호출 (hash + displayName)
3) Function: users 컬렉션에서 phoneHash 매칭 → users/{uid}/contacts/{hash} 업데이트
4) Client: contacts 서브컬렉션 구독 → 친구목록 렌더링

### C. PTT 통신(1:1 / 그룹 Mesh)
1) Call 생성: calls/{callId}
2) Signaling: calls/{callId}/signals에 offer/answer/ice 교환
3) WebRTC 연결이 성립되면, 마이크 트랙을 mute 상태로 유지
4) PTT 버튼 press: (그룹이면 플로어 락 획득 후) 트랙 enabled=true
5) release: enabled=false

## 3) Mermaid Diagram

```mermaid
flowchart LR
  subgraph Mobile[Flutter App]
    UI[PTT UI / Friends / Groups]
    AUTH[Firebase Auth OTP]
    CONTACTS[Contacts → Normalize → Hash]
    RTC[WebRTC Audio]
    SIG[Firestore Signaling Listener]
    FCM[FCM Token]
  end

  subgraph Firebase[Firebase Backend]
    FA[Auth]
    FS[Firestore]
    CF[Cloud Functions]
    MSG[FCM]
    HOST[Hosting Invite Landing]
  end

  UI --> AUTH --> FA
  CONTACTS --> CF --> FS
  SIG <--> FS
  RTC <--> RTC
  FCM --> FS
  CF --> MSG
  UI --> HOST
```

## 4) 그룹 확장(차세대)
- Mesh는 N명에서 N*(N-1)/2 연결이 필요 → 6명부터 급격히 비효율
- 다음 단계:
  - SFU(LiveKit/mediasoup/Janus) 도입
  - Firestore는 signaling/권한/메타데이터만 담당
