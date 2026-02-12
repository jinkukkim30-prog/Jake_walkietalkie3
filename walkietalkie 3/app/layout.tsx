import './globals.css';

export const metadata = {
  title: '워키토키 | WalkieTalkie',
  description: '무전기처럼 누르고 말하는 PTT 보이스 메신저',
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ko">
      <body>
        <div className="container">
          {children}
          <div className="footer">
            <div className="hr" />
            <div style={{display:'flex', justifyContent:'space-between', flexWrap:'wrap', gap: 12}}>
              <span>© {new Date().getFullYear()} WalkieTalkie</span>
              <span style={{display:'flex', gap: 12}}>
                <a href="/terms" className="small">이용약관</a>
                <a href="/privacy" className="small">개인정보 처리방침</a>
              </span>
            </div>
          </div>
        </div>
      </body>
    </html>
  );
}
