import assert from "node:assert/strict";
import test from "node:test";

let handler;
globalThis.Deno = {
  env: {
    get: (key) => ({
      SUPABASE_URL: "https://synthetic.invalid",
      SUPABASE_ANON_KEY: "synthetic-public",
      SUPABASE_SERVICE_ROLE_KEY: "synthetic-server",
    })[key],
  },
  serve: (callback) => { handler = callback; },
};
await import("./index.ts");

const request = (body, token = "synthetic-a") => new Request("https://synthetic.invalid/delete", {
  method: "POST",
  headers: {
    "Content-Type": "application/json",
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
  },
  body: JSON.stringify(body),
});

function fakeEndpoints(context, {
  verifiedId = "a", passwordStatus = 200, rpc = true, loseResponse = false,
} = {}) {
  const calls = [];
  const owners = new Set(["a", "b"]);
  context.mock.method(globalThis, "fetch", async (url, options) => {
    const path = new URL(url).pathname;
    calls.push(path);
    if (path === "/auth/v1/user") {
      assert.equal(options.headers.Authorization, "Bearer synthetic-a");
      return Response.json({ id: "a", email: "a@example.invalid" });
    }
    if (path === "/auth/v1/token") {
      assert.deepEqual(JSON.parse(options.body), {
        email: "a@example.invalid", password: " synthetic password ",
      });
      return Response.json(
        { access_token: "temporary", user: { id: verifiedId } },
        { status: passwordStatus },
      );
    }
    if (path === "/auth/v1/logout") {
      assert.equal(options.headers.Authorization, "Bearer temporary");
      return new Response(null, { status: 204 });
    }
    assert.equal(path, "/rest/v1/rpc/delete_verified_mindfulspace_account");
    assert.equal(options.headers.Authorization, "Bearer synthetic-server");
    const { account_id } = JSON.parse(options.body);
    assert.equal(account_id, "a");
    const deleted = rpc && owners.delete(account_id);
    if (loseResponse) throw new Error("Synthetic dropped response after commit");
    return Response.json(deleted);
  });
  return { calls, owners };
}

test("requires authentication and rejects client-selected targets", async (context) => {
  const { calls } = fakeEndpoints(context);
  assert.equal((await handler(request({ password: "synthetic" }, null))).status, 401);
  assert.equal((await handler(request({ password: "synthetic", userId: "b" }))).status, 400);
  assert.deepEqual(calls, ["/auth/v1/user"]);
});

test("rejects a password grant belonging to another account", async (context) => {
  const { calls, owners } = fakeEndpoints(context, { verifiedId: "b" });
  assert.equal((await handler(request({ password: " synthetic password " }))).status, 403);
  assert.equal(calls.at(-1), "/auth/v1/logout");
  assert.deepEqual([...owners], ["a", "b"]);
});

test("wrong password cannot reach the deletion RPC", async (context) => {
  const { calls } = fakeEndpoints(context, { passwordStatus: 400 });
  assert.equal((await handler(request({ password: " synthetic password " }))).status, 403);
  assert.equal(calls.at(-1), "/auth/v1/token");
});

test("deletes only the verified caller and confirms positive results once", async (context) => {
  const { owners } = fakeEndpoints(context);
  const results = await Promise.all([
    handler(request({ password: " synthetic password " })),
    handler(request({ password: " synthetic password " })),
  ]);
  assert.deepEqual(results.map((response) => response.status).sort(), [200, 409]);
  const confirmed = results.find((response) => response.status === 200);
  assert.deepEqual(await confirmed.json(), { deleted: true });
  assert.deepEqual([...owners], ["b"]);
});

test("an unconfirmed deletion returns no success", async (context) => {
  const { owners } = fakeEndpoints(context, { rpc: false });
  const response = await handler(request({ password: " synthetic password " }));
  assert.equal(response.status, 409);
  assert.deepEqual(await response.json(), { error: "unconfirmed" });
  assert.deepEqual([...owners], ["a", "b"]);
});


test("a lost response after deletion is still reported as unconfirmed", async (context) => {
  const { owners } = fakeEndpoints(context, { loseResponse: true });
  const response = await handler(request({ password: " synthetic password " }));
  assert.equal(response.status, 502);
  assert.deepEqual(await response.json(), { error: "unconfirmed" });
  assert.deepEqual([...owners], ["b"]);
});
