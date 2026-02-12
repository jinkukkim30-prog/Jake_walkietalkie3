'use client';

import { useEffect, useMemo, useState } from 'react';

type Props = {
  token: string;
  fallbackUrl?: string;
  androidUrl?: string;
  iosUrl?: string;
  scheme?: string;
};

export default function InviteClient({ token, fallbackUrl, androidUrl, iosUrl, scheme }: Props) {
  const deepLink = useMemo(() => {
    const s = scheme ?? 'walkietalkie';
    const url = `${s}://invite?token=${encodeURIComponent(token)}`;
    return url;
  }, [token, scheme]);

  const [attempted, setAttempted] = useState(false);

  useEffect(() => {
    // Attempt to open the app. If not installed, the browser will stay here.
    // We then show store buttons. This is a common, policy-friendly fallback pattern.
    // (Universal Links / App Links are recommended for production.)
    if (attempted) return;
    setAttempted(true);

    const t = window.setTimeout(() => {
      // Do nothing; user can choose store buttons.
    }, 1200);

    window.location.href = deepLink;

    return () => window.clearTimeout(t);
  }, [deepLink, attempted]);

  return (
    <div className="card">
      <h2 className="h2">앱으로 열기</h2>
      <p className="small" style={{lineHeight: 1.7}}>
        앱이 설치되어 있으면 자동으로 열립니다. 설치되어 있지 않으면 아래 버튼으로 설치하세요.
      </p>

      <div className="row" style={{marginTop: 10}}>
        <button className="btn primary" onClick={() => (window.location.href = deepLink)}>
          다시 열기
        </button>
        <a className="btn" href={fallbackUrl ?? '/'}>홈</a>
      </div>

      <div className="hr" />

      <div className="row">
        <a className="btn primary" href={androidUrl ?? '#'}>Android 설치</a>
        <a className="btn primary" href={iosUrl ?? '#'}>iOS 설치</a>
      </div>

      <p className="small" style={{marginTop: 12}}>
        Deep link: <span className="code">{deepLink}</span>
      </p>
    </div>
  );
}
