// 건축물대장 조회. 로그인한 회원만 쓸 수 있다: 대장 자료는 공개지만 하루 조회 한도가 있어 남이 쓰면 회원이 못 쓰게 된다
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const BASE = "https://apis.data.go.kr/1613000/BldRgstHubService";

type Lot = { sigunguCd: string; bjdongCd: string; bun: string; ji: string };

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function call(op: string, key: string, p: Lot) {
  const url = `${BASE}/${op}?serviceKey=${key}` +
    `&sigunguCd=${p.sigunguCd}&bjdongCd=${p.bjdongCd}` +
    `&bun=${p.bun}&ji=${p.ji}` +
    `&_type=json&numOfRows=100&pageNo=1`;
  try {
    const res = await fetch(url);
    const data = await res.json();
    return data?.response?.body?.items?.item ?? null;
  } catch (_e) {
    return null;
  }
}

// 공개 키는 회원이 아니므로 여기서 걸린다
async function isMember(auth: string | null): Promise<boolean> {
  if (!auth) return false;
  const res = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
    headers: { Authorization: auth, apikey: Deno.env.get("SUPABASE_ANON_KEY")! },
  });
  if (!res.ok) return false;
  return Boolean((await res.json())?.id);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "method" });
  try {
    if (!(await isMember(req.headers.get("Authorization")))) return reply(401, { error: "login" });

    const b = await req.json().catch(() => null);
    const p: Lot = {
      sigunguCd: String(b?.sigunguCd ?? ""),
      bjdongCd: String(b?.bjdongCd ?? ""),
      bun: String(b?.bun ?? ""),
      ji: String(b?.ji ?? ""),
    };
    if (!/^\d{5}$/.test(p.sigunguCd) || !/^\d{5}$/.test(p.bjdongCd) || !/^\d{4}$/.test(p.bun) || !/^\d{4}$/.test(p.ji)) {
      return reply(400, { error: "input" });
    }

    const key = Deno.env.get("BLD_API_KEY")!;
    if (b.only === "title") return reply(200, { title: await call("getBrTitleInfo", key, p) });

    const [title, recap, floor, expos, area] = await Promise.all([
      call("getBrTitleInfo", key, p),
      call("getBrRecapTitleInfo", key, p),
      call("getBrFlrOulnInfo", key, p),
      call("getBrExposInfo", key, p),
      call("getBrExposPubuseAreaInfo", key, p),
    ]);
    return reply(200, { title, recap, floor, expos, area });
  } catch (e) {
    console.error("[building-info]", e);
    return reply(500, { error: "server" });
  }
});
