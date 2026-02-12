const appName = process.env.NEXT_PUBLIC_APP_NAME ?? '워키토키';
const androidUrl = process.env.NEXT_PUBLIC_ANDROID_STORE_URL ?? '#';
const iosUrl = process.env.NEXT_PUBLIC_IOS_STORE_URL ?? '#';
const scheme = process.env.NEXT_PUBLIC_APP_SCHEME ?? 'walkietalkie';

export default function HomePage() {
  return (
    <main>
      <div className="badge">PTT • Walkie-Talkie Voice Messenger</div>
      <h1 className="h1">{appName}</h1>
      <p className="small" style={{fontSize: 15, lineHeight: 1.6}}>
        무전기처럼 <b>버튼을 누르고 말하면</b> 상대방 스피커로 바로 재생되는 보이스 메신저 MVP 템플릿입니다.
        <br />
        이 페이지는 <b>Vercel</b>에서 호스팅되어, 친구에게 설치 링크(초대 URL)를 공유하는 용도로 사용합니다.
      </p>

      <div className="hr" />

      <div className="card">
        <h2 className="h2">설치</h2>
        <div className="row" style={{marginTop: 10}}>
          <a className="btn primary" href={androidUrl}>Android 설치</a>
          <a className="btn primary" href={iosUrl}>iOS 설치</a>
          <a className="btn" href={`/invite/demo-token`}>초대 링크 예시</a>
        </div>
        <p className="small" style={{marginTop: 10}}>
          앱 커스텀 URL 스킴: <span className="code">{scheme}://</span>
        </p>
      </div>

      <div className="hr" />

      <div className="card">
        <h2 className="h2">개발자 안내</h2>
        <ul className="small" style={{lineHeight: 1.7, margin: 0, paddingLeft: 18}}>
          <li>모바일 앱 소스: <span className="code">apps/mobile_flutter</span></li>
          <li>Firebase Functions: <span className="code">functions</span></li>
          <li>Firestore Rules/Indexes: <span className="code">firebase/</span></li>
        </ul>
        <p className="small" style={{marginTop: 10}}>
          Vercel에서 이 저장소를 Import하면, 루트의 Next.js 앱(이 페이지)이 자동으로 배포됩니다.
        </p>
      </div>
    </main>
  );
}
