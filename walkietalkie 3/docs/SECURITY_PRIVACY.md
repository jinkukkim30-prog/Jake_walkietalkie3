# SECURITY & PRIVACY

## 연락처 처리 원칙
- 가능한 한 **연락처 원문(전화번호)**는 서버로 보내지 않습니다.
- 클라이언트에서 E.164 정규화 후 `SHA-256(phoneE164)` 형태의 **해시(contactHash)**만 전송합니다.
- 서버(Firebase Functions)는 phoneHash가 일치하는 user를 찾아서, 사용자 개인 공간(`users/{uid}/contacts`)에만 결과를 씁니다.

> 주의: 전화번호는 엔트로피가 낮아 해시만으로도 역추정 위험이 있습니다.
> - 더 강한 보호가 필요하면: 서버 pepper를 이용한 HMAC, PSI(Private Set Intersection), 또는 안전한 연락처 매칭 서비스 도입 고려

## Firestore 접근 제어(요약)
- users/{uid}: 본인만 읽기/쓰기
- users/{uid}/contacts: 본인만 읽기/쓰기
- groups/{groupId}: 오너만 쓰기, 멤버는 읽기
- groups/{groupId}/members/{uid}: 
  - 오너: 생성/삭제/멤버관리
  - 멤버: 본인 doc의 mute 필드 업데이트, 본인 doc 삭제(나가기)

## WebRTC 보안
- WebRTC는 기본적으로 DTLS-SRTP로 전송 암호화됨
- 추가 E2EE(Insertable Streams)는 차후 로드맵

## Abuse/Spam 방지(추천)
- OTP 과도 요청 제한(레이트 리밋)
- 신고/차단
- 초대 메시지 템플릿 제한
