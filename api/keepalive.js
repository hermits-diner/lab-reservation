// Supabase 무료 프로젝트가 7일 동안 쓰이지 않아 잠드는 것을 막는 함수.
// Vercel 크론이 하루 한 번 부르고, 데이터베이스를 몇 번 읽기만 한다.
//
// Vercel 환경 변수:
//   SUPABASE_URL              예: https://xxxx.supabase.co
//   SUPABASE_PUBLISHABLE_KEY  공개용 키 (읽기만 하므로 관리자용 비밀 키는 쓰지 않는다)
//   CRON_SECRET               Vercel 크론만 이 함수를 부를 수 있게 하는 값

const READS = [
  "labs?select=id&limit=1",
  "reservations?select=id&limit=1",
  "labs?select=name&order=sort_order&limit=3",
];

module.exports = async (req, res) => {
  const secret = process.env.CRON_SECRET;
  if (!secret || req.headers.authorization !== `Bearer ${secret}`) {
    return res.status(401).json({ ok: false, error: "unauthorized" });
  }

  const url = (process.env.SUPABASE_URL || "").replace(/\/+$/, "");
  const key = process.env.SUPABASE_PUBLISHABLE_KEY || "";
  if (!url || !key) {
    return res.status(500).json({ ok: false, error: "SUPABASE_URL 또는 SUPABASE_PUBLISHABLE_KEY가 비어 있어요." });
  }

  const results = [];
  for (const path of READS) {
    const started = Date.now();
    try {
      const r = await fetch(`${url}/rest/v1/${path}`, {
        headers: { apikey: key, Authorization: `Bearer ${key}` },
      });
      results.push({ path, status: r.status, ms: Date.now() - started });
    } catch (err) {
      results.push({ path, status: 0, error: String(err && err.message || err) });
    }
  }

  const ok = results.every((r) => r.status >= 200 && r.status < 300);
  console.log(JSON.stringify({ keepalive: ok ? "ok" : "fail", results }));
  return res.status(ok ? 200 : 502).json({ ok, at: new Date().toISOString(), results });
};
