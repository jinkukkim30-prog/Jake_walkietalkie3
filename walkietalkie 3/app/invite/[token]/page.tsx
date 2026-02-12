import InviteClient from './InviteClient';
import { getInviteByToken } from '../../../lib/invites';

export default async function InvitePage({ params }: { params: { token: string } }) {
  const token = params.token;
  const invite = await getInviteByToken(token);

  const appName = process.env.NEXT_PUBLIC_APP_NAME ?? '워키토키';
  const androidUrl = process.env.NEXT_PUBLIC_ANDROID_STORE_URL ?? '#';
  const iosUrl = process.env.NEXT_PUBLIC_IOS_STORE_URL ?? '#';
  const scheme = process.env.NEXT_PUBLIC_APP_SCHEME ?? 'walkietalkie';

  return (
    <main>
      <div className="badge">초대 링크</div>
      <h1 className="h1">{appName} 초대</h1>

      <div className="card" style={{marginBottom: 14}}>
        <h2 className="h2">초대 정보</h2>
        <p className="small" style={{lineHeight: 1.7}}>
          토큰: <span className="code">{token}</span>
          <br />
          그룹: <b>{invite?.groupName ?? '알 수 없음(또는 Firebase 미설정)'}</b>
          <br />
          초대한 사람: <b>{invite?.inviterName ?? '알 수 없음'}</b>
        </p>
        <p className="small">
          * Firebase Admin 환경변수가 설정되지 않은 경우, 초대 정보 조회는 생략되고 설치/딥링크만 제공합니다.
        </p>
      </div>

      <InviteClient
        token={token}
        fallbackUrl="/"
        androidUrl={androidUrl}
        iosUrl={iosUrl}
        scheme={scheme}
      />
    </main>
  );
}
