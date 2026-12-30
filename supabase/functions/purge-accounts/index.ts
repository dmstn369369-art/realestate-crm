// 탈퇴를 신청하고 30일이 지난 회원의 사진 파일과 자료를 지운다. 매일 새벽 서버 예약이 부른다.
// 누가 불러도 "기한이 지난 것"만 지우므로 비밀번호가 없다. 결과에는 아무 정보도 담지 않는다.
// 순서: 기한이 지난 회원 표시 → 사진 파일 → 자료와 계정. 중간에 실패하면 다음 날 이어서 한다
const URL_ = Deno.env.get("SUPABASE_URL")!;
const KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const headers = { Authorization: `Bearer ${KEY}`, apikey: KEY, "Content-Type": "application/json" };

async function call(path: string, method: string, body: unknown) {
  const res = await fetch(`${URL_}${path}`, { method, headers, body: JSON.stringify(body) });
  if (!res.ok) throw new Error(`${method} ${path.split("?")[0]} ${res.status}`);
  return await res.json();
}

type File = { bucket: string; name: string };

async function removeFiles(files: File[]) {
  for (const bucket of new Set(files.map((f) => f.bucket))) {
    const names = files.filter((f) => f.bucket === bucket).map((f) => f.name);
    for (let i = 0; i < names.length; i += 100) {
      await call(`/storage/v1/object/${bucket}`, "DELETE", { prefixes: names.slice(i, i + 100) });
    }
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("method", { status: 405 });
  let failed = 0;
  try {
    const due = await call("/rest/v1/rpc/claim_due_deletions", "POST", {}) as { user_id: string; files: File[] }[];
    let done = 0;
    for (const m of due) {
      try {
        await removeFiles(m.files);
        if (await call("/rest/v1/rpc/purge_claimed_member", "POST", { p_uid: m.user_id }) === true) done++;
      } catch (e) {
        failed++;
        console.error("purge failed:", (e as Error).message);
      }
    }
    console.log(`due=${due.length} done=${done} failed=${failed}`);
  } catch (e) {
    failed++;
    console.error("claim failed:", (e as Error).message);
  }
  return new Response(JSON.stringify({ ok: failed === 0 }), {
    status: failed ? 500 : 200,
    headers: { "Content-Type": "application/json" },
  });
});
