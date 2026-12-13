// 매일 새벽 5시(KST) 정각에 GitHub Actions 수집 실행을 깨우는 Vercel Cron 함수.
// GitHub 자체 예약(schedule)은 몇 시간씩 밀리므로, 시각이 정확한 Vercel Cron 이 workflow_dispatch 를 호출한다.
// 필요한 환경변수: GH_DISPATCH_TOKEN (GitHub 토큰, Actions: Read and write), CRON_SECRET (Vercel 이 자동으로 Authorization 헤더에 넣어 줌)
export const config = { maxDuration: 15 };

const REPO = "syrccm/youngim";
const WORKFLOW = "update.yml";

export default async function handler(req, res) {
  const secret = process.env.CRON_SECRET;
  if (secret && req.headers.authorization !== `Bearer ${secret}`) {
    return res.status(401).json({ ok: false, error: "unauthorized" });
  }
  const token = process.env.GH_DISPATCH_TOKEN;
  if (!token) return res.status(500).json({ ok: false, error: "GH_DISPATCH_TOKEN 환경변수 없음" });

  const r = await fetch(`https://api.github.com/repos/${REPO}/actions/workflows/${WORKFLOW}/dispatches`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${token}`,
      "Accept": "application/vnd.github+json",
      "X-GitHub-Api-Version": "2022-11-28",
      "User-Agent": "youngim-cron",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ ref: "main" }),
  });
  const text = await r.text();
  res.status(r.status === 204 ? 200 : 502).json({ ok: r.status === 204, github_status: r.status, detail: text.slice(0, 300) });
}
