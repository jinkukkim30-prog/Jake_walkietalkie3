export default function PrivacyPage() {
  return (
    <main>
      <div className="badge">Legal</div>
      <h1 className="h1">개인정보 처리방침 (템플릿)</h1>
      <div className="card">
        <p className="small" style={{lineHeight: 1.8}}>
          이 문서는 개발 중인 MVP 템플릿입니다. 실제 서비스 배포 전, 법무/정책 검토를 거쳐
          국가/지역 규정에 맞는 개인정보 처리방침을 반드시 작성하세요.
          <br /><br />
          수집 항목(예): 전화번호(로그인), 표시 이름/프로필, 연락처 해시(매칭용), 디바이스 토큰(푸시 알림),
          통신 메타데이터(품질 개선 목적).
          <br />
          음성 데이터는 기본적으로 WebRTC로 P2P 전송되며(또는 SFU 경유), 서버에 저장하지 않는 것을 기본 원칙으로 설계합니다.
        </p>
      </div>
    </main>
  );
}
