const url = Deno.env.get("SUPABASE_URL");
const publicKey = Deno.env.get("SUPABASE_ANON_KEY");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

function reply(status: number, body: Record<string, unknown>): Response {
  return Response.json(body, {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return reply(405, { error: "method" });
  if (!url || !publicKey || !serviceKey) return reply(503, { error: "unavailable" });

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return reply(401, { error: "session" });

  try {
    const caller = await fetch(`${url}/auth/v1/user`, {
      headers: { apikey: publicKey, Authorization: authorization },
    });
    if (!caller.ok) {
      return reply(caller.status >= 500 ? 503 : 401, { error: "session" });
    }
    const { id, email } = await caller.json();
    if (typeof id !== "string" || typeof email !== "string") {
      return reply(403, { error: "identity" });
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return reply(400, { error: "input" });
    }
    if (typeof body?.password !== "string" || !body.password ||
        Object.keys(body).length !== 1) {
      return reply(400, { error: "input" });
    }

    const verified = await fetch(`${url}/auth/v1/token?grant_type=password`, {
      method: "POST",
      headers: { apikey: publicKey, "Content-Type": "application/json" },
      body: JSON.stringify({ email, password: body.password }),
    });
    if (!verified.ok) {
      const status = verified.status === 429 ? 429 : verified.status >= 500 ? 503 : 403;
      return reply(status, { error: "identity" });
    }
    const verification = await verified.json();
    if (typeof verification.access_token !== "string") {
      return reply(503, { error: "unavailable" });
    }

    // Retire the temporary password-grant session before the destructive call.
    const retired = await fetch(`${url}/auth/v1/logout?scope=local`, {
      method: "POST",
      headers: { apikey: publicKey, Authorization: `Bearer ${verification.access_token}` },
    });
    if (!retired.ok) return reply(503, { error: "unavailable" });
    if (verification.user?.id !== id) return reply(403, { error: "identity" });

    const result = await fetch(`${url}/rest/v1/rpc/delete_verified_mindfulspace_account`, {
      method: "POST",
      headers: {
        apikey: serviceKey, Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ account_id: id }),
    });
    if (!result.ok) return reply(502, { error: "unconfirmed" });
    return await result.json() === true
      ? reply(200, { deleted: true })
      : reply(409, { error: "unconfirmed" });
  } catch {
    return reply(502, { error: "unconfirmed" });
  }
});
