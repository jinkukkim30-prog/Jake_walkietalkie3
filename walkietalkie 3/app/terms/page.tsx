export default function TermsPage() {
  return (
    <main>
      <div className="badge">Legal</div>
      <h1 className="h1">이용약관 (템플릿)</h1>
      <div className="card">
        <p className="small" style={{lineHeight: 1.8}}>
          이 문서는 개발 중인 MVP 템플릿입니다. 실제 서비스 배포 전, 법무/정책 검토를 거쳐
          국가/지역 규정에 맞는 이용약관을 반드시 작성하세요.
          <br /><br />
          예: 금지 행위(스팸/괴롭힘/불법 콘텐츠), 계정 정지 정책, 면책, 서비스 변경/중단, 분쟁 해결 관할 등.
        </p>
      </div>
    </main>
  );
}
