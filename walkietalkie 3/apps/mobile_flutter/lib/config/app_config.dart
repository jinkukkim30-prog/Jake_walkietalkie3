class AppConfig {
  /// 초대 랜딩 URL (Firebase Hosting 또는 자체 도메인)
  /// 예: https://yourdomain.com/
  static const String inviteLandingUrl = 'https://YOUR_VERCEL_DOMAIN/';

  /// 전화번호 정규화에 실패했을 때 임시로 붙일 기본 국가 코드(예: 한국 +82)
  /// 실제 서비스에서는 libphonenumber 기반 정규화를 권장합니다.
  static const String defaultCountryCallingCode = '+82';

  /// 그룹 Mesh 상한(권장). 그 이상은 SFU 도입을 고려하세요.
  static const int maxGroupSizeMvp = 6;

  /// 그룹 플로어 락 만료(초)
  static const int floorLockTtlSeconds = 12;

  /// 플로어 락 갱신 주기(초) — PTT 누르는 동안 주기적으로 expiresAt 연장
  static const int floorLockHeartbeatSeconds = 4;

  /// ICE 서버(STUN/TURN) 설정
  /// - TURN 서버를 추가하면 모바일 환경에서 연결 성공률이 크게 올라갑니다.
  static const List<Map<String, dynamic>> iceServers = [
    {'urls': ['stun:stun.l.google.com:19302']},
    // TODO: TURN 서버 추가 예시
    // {'urls': ['turn:turn.yourdomain.com:3478'], 'username': 'user', 'credential': 'pass'},
  ];
}
