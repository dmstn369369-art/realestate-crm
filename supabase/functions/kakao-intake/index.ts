// 카톡으로 고객 추가: 붙여넣은 카톡을 AI로 칸별 정리해 돌려준다. 저장은 하지 않는다.
// 순서: 로그인·허용 계정·하루 한도 확인 → AI 호출
// 비밀 키 ANTHROPIC_API_KEY 는 Supabase Secrets 에만 둔다. 카톡 내용은 로그에도 남기지 않는다.
import Anthropic from "npm:@anthropic-ai/sdk@1.19.0";
import { zodOutputFormat } from "npm:@anthropic-ai/sdk@1.19.0/helpers/zod";
import { IntakeSchema } from "./schema.ts";
import { SYSTEM_PROMPT, userMessage } from "./prompt.ts";

const MAX_CHARS = 5000;
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
const fail = (status: number, code: string) => reply(status, { error: code });

// 호출한 사람의 로그인 토큰 그대로 DB 함수를 부른다 (토큰 검증은 DB 쪽에서 함). 권한이 없으면 null
async function rpc(name: string, auth: string): Promise<unknown> {
  const res = await fetch(`${Deno.env.get("SUPABASE_URL")}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { Authorization: auth, apikey: Deno.env.get("SUPABASE_ANON_KEY")!, "Content-Type": "application/json" },
    body: "{}",
  });
  if ([401, 403, 404].includes(res.status)) return null;
  if (!res.ok) throw new Error(`${name} ${res.status}`);
  return await res.json();
}

function kstNow(): string {
  const d = new Date(Date.now() + 9 * 3600_000);
  return `${d.toISOString().slice(0, 16).replace("T", " ")} (${"일월화수목금토"[d.getUTCDay()]}요일)`;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return fail(405, "method");
  const auth = req.headers.get("Authorization");
  if (!auth) return fail(401, "denied");

  let text = "";
  try {
    const body = await req.json();
    if (typeof body?.text === "string") text = body.text.trim();
  } catch { /* 아래에서 빈 글로 처리 */ }

  try {
    // 허용된 계정인지 먼저 본다. 아닌 사람에게는 다른 상태를 알려주지 않는다
    if ((await rpc("ai_intake_allowed", auth)) !== true) return fail(403, "denied");
    if (!text) return fail(400, "empty");
    if (text.length > MAX_CHARS) return fail(400, "too_long");
    const key = Deno.env.get("ANTHROPIC_API_KEY");
    if (!key) return fail(503, "no_key");
    // AI를 부르기 직전에 센다
    const gate = await rpc("ai_intake_begin", auth);
    if (gate !== "ok") return gate === "limit" ? fail(429, "limit") : fail(403, "denied");

    const client = new Anthropic({ apiKey: key, timeout: 45_000, maxRetries: 1 });
    const res = await client.messages.parse({
      model: "claude-haiku-5-5",
      max_tokens: 8000,
      system: [{ type: "text", text: SYSTEM_PROMPT, cache_control: { type: "ephemeral" } }],
      messages: [{ role: "user", content: userMessage(kstNow(), text) }],
      output_config: { effort: "low", format: zodOutputFormat(IntakeSchema) },
    });
    const u = res.usage; // 요금 확인용 숫자만 남긴다
    console.log(JSON.stringify({ in: u.input_tokens, cacheWrite: u.cache_creation_input_tokens, cacheRead: u.cache_read_input_tokens, out: u.output_tokens, stop: res.stop_reason }));
    if (res.stop_reason !== "end_turn" || !res.parsed_output) return fail(502, "unreadable");
    return reply(200, res.parsed_output);
  } catch (e) {
    // 오류 글에 카톡 내용이 섞일 수 있어 종류와 번호만 남긴다
    const status = e instanceof Anthropic.APIError ? e.status : undefined;
    console.error("kakao-intake", e instanceof Error ? e.name : "error", status ?? "");
    if (e instanceof Anthropic.AuthenticationError || e instanceof Anthropic.PermissionDeniedError) return fail(502, "bad_key");
    if (e instanceof Anthropic.RateLimitError) return fail(502, "busy");
    if (e instanceof Anthropic.BadRequestError) return fail(502, /credit|billing/i.test(e.message) ? "no_credit" : "ai_error");
    return fail(502, "ai_error");
  }
});
