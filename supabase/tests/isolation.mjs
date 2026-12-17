import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { isDeepStrictEqual } from 'node:util';

const local = 'http://127.0.0.1:54321';
let status;
try {
  status = JSON.parse(readFileSync(0, 'utf8'));
} catch {
  throw new Error('Supabase CLI did not return valid status JSON');
}
assert.ok(status.API_URL === local, 'Expected the isolated Supabase API');
const { ANON_KEY: anon, SERVICE_ROLE_KEY: admin } = status;
assert.ok(anon && admin && anon !== admin, 'Missing local stack credentials');

async function request(path, { token = anon, method = 'GET', payload, merge } = {}) {
  const headers = {
    apikey: token === admin ? admin : anon,
    Authorization: `Bearer ${token}`,
    'Content-Type': 'application/json',
    Prefer: merge
      ? 'return=representation,resolution=merge-duplicates'
      : 'return=representation',
  };
  const response = await fetch(local + path, {
    method,
    headers,
    body: payload === undefined ? undefined : JSON.stringify(payload),
    redirect: 'error',
    signal: AbortSignal.timeout(15_000),
  });
  const contents = await response.text();
  try {
    return { status: response.status, body: contents ? JSON.parse(contents) : null };
  } catch {
    throw new Error(`Unexpected non-JSON response: HTTP ${response.status}`);
  }
}

function successful(result, label) {
  assert.ok(result.status >= 200 && result.status < 300, `${label}: HTTP ${result.status}`);
  return result.body;
}

function denied(result, label) {
  const permissionDenied = [401, 403].includes(result.status);
  const noRows = result.status === 200 && Array.isArray(result.body) && result.body.length === 0;
  assert.ok(permissionDenied || noRows, `${label}: HTTP ${result.status} did not verify denial`);
}

async function account() {
  const email = `mindfulspace-${randomUUID()}@example.invalid`;
  const password = `Qa!9-${randomUUID()}`;
  const user = successful(await request('/auth/v1/admin/users', {
    token: admin, method: 'POST', payload: { email, password, email_confirm: true },
  }), 'Create synthetic account');
  const session = successful(await request('/auth/v1/token?grant_type=password', {
    method: 'POST', payload: { email, password },
  }), 'Sign in synthetic account');
  assert.ok(user.id && session.user.id === user.id && session.access_token);
  return {
    id: user.id, email, password,
    token: session.access_token, refreshToken: session.refresh_token,
  };
}

async function emailCallback(email, type) {
  const mail = 'http://127.0.0.1:54324/api/v1';
  const options = { redirect: 'error', signal: AbortSignal.timeout(5_000) };
  for (let attempt = 0; attempt < 15; attempt++) {
    const query = encodeURIComponent(`to:${email}`);
    const result = await fetch(`${mail}/search?query=${query}`, options);
    assert.ok(result.ok, 'Local email testing service unavailable');
    for (const { ID: id } of (await result.json()).messages ?? []) {
      const message = await fetch(`${mail}/message/${encodeURIComponent(id)}`, options);
      assert.ok(message.ok, 'Local email message unavailable');
      const contents = await message.json();
      const links = (contents.HTML ?? '').matchAll(/href="([^"]+)"/g);
      for (const [, href] of links) {
        const address = href.replaceAll('&amp;', '&');
        if (!URL.canParse(address)) continue;
        const link = new URL(address);
        if (link.pathname !== '/auth/v1/verify' || link.searchParams.get('type') !== type) continue;
        assert.ok(['127.0.0.1', 'localhost'].includes(link.hostname) && link.port === '54321',
          'Unexpected email verification URL');
        const response = await fetch(local + link.pathname + link.search, {
          redirect: 'manual', signal: AbortSignal.timeout(5_000),
        });
        const location = response.headers.get('Location');
        assert.ok(response.status >= 300 && response.status < 400 && URL.canParse(location),
          'Email verification did not return a callback');
        const callback = new URL(location);
        assert.ok(callback.protocol === 'mindfulspace:' &&
          callback.hostname === 'auth-callback' && callback.pathname === '/',
        'Unexpected mobile callback');
        const code = callback.searchParams.get('code');
        assert.ok(code, 'Mobile callback did not include a PKCE code');
        return code;
      }
    }
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  throw new Error(`Local mail did not deliver the expected ${type} callback`);
}

async function pkce(start, email, details = {}) {
  const code_verifier = randomBytes(32).toString('base64url');
  const redirect = encodeURIComponent('mindfulspace://auth-callback/');
  const response = successful(await request(`/auth/v1/${start}?redirect_to=${redirect}`, {
    method: 'POST',
    payload: {
      ...details, email, code_challenge_method: 's256',
      code_challenge: createHash('sha256').update(code_verifier).digest('base64url'),
    },
  }), `Start ${start} email flow`);
  assert.ok(!response?.access_token, 'Email verification was bypassed');
  const auth_code = await emailCallback(email, start === 'signup' ? 'signup' : 'recovery');
  const exchange = () => request('/auth/v1/token?grant_type=pkce', {
    method: 'POST', payload: { auth_code, code_verifier },
  });
  const session = successful(await exchange(), `Exchange ${start} code`);
  assert.ok(session.user.email === email && session.access_token, 'Callback returned the wrong account');
  const replay = await exchange();
  const hasAccessToken = Boolean(replay.body?.access_token);
  const hasRefreshToken = Boolean(replay.body?.refresh_token);

  console.log(JSON.stringify({
    test: 'PKCE replay',
    flow: start,
    status: replay.status,
    flowStateNotFound: replay.body?.error_code === 'flow_state_not_found',
    hasAccessToken,
    hasRefreshToken,
  }));

  assert.ok(
    !hasAccessToken && !hasRefreshToken,
    'PKCE replay returned authentication credentials'
  );

  assert.ok(
    [400, 401, 403, 422].includes(replay.status) ||
      (replay.status === 404 &&
        replay.body?.error_code === 'flow_state_not_found'),
    `Unexpected PKCE replay response: HTTP ${replay.status}`
  );
  return session;
}

const authEmail = `mindfulspace-auth-${randomUUID()}@example.invalid`;
const initialPassword = `Qa!9-${randomUUID()}`;
const signup = await pkce('signup', authEmail, {
  password: initialPassword, data: { name: 'Synthetic email verification' },
});
const change = (token, payload) => request('/auth/v1/user', { token, method: 'PUT', payload });
const retryPassword = `Qa!9-${randomUUID()}`;
for (const credentials of [{}, { current_password: 'Incorrect local password' }]) {
  const result = await change(signup.access_token, { ...credentials, password: retryPassword });
  assert.ok([400, 401, 403, 422].includes(result.status), 'Current password check was bypassed');
}
const recovered = await pkce('recover', authEmail);
assert.ok(recovered.user.id === signup.user.id, 'Recovery switched accounts');
const weak = await change(recovered.access_token, { password: 'short' });
assert.ok([400, 422].includes(weak.status), 'Server accepted a weak recovery password');
const changed = successful(await change(recovered.access_token, { password: retryPassword }),
  'Apply recovered password');
assert.ok(changed.id === signup.user.id, 'Recovery changed the wrong account');
successful(await request('/auth/v1/token?grant_type=password', {
  method: 'POST', payload: { email: authEmail, password: retryPassword },
}), 'Sign in with recovered password');
console.log('Verified local email confirmation and PKCE recovery');

const a = await account();
const b = await account();
const requestId = randomUUID();
const tables = [
  { name: 'profiles', owner: 'id', row: (user) => ({ name: 'Synthetic profile', email: user.email }), update: true },
  { name: 'journal_entries', row: () => ({ content: 'Synthetic journal', mood: 'Happy', client_request_id: requestId }), duplicate: true, delete: true },
  { name: 'moods', row: () => ({ mood: 'Happy' }) },
  { name: 'meditation_sessions', row: () => ({ minutes: 5, duration: 5 }) },
  { name: 'affirmation_favorites', row: () => ({ affirmation: 'Synthetic favorite' }), duplicate: true, delete: true },
  { name: 'gratitude_entries', row: () => ({ content: 'Synthetic gratitude', client_request_id: requestId }), duplicate: true, delete: true },
];
const preservedB = new Map();

for (const table of tables) {
  const { name, owner = 'user_id' } = table;
  const route = `/rest/v1/${name}`;
  const owned = (user) => `${route}?${owner}=eq.${user.id}`;
  const data = (user) => ({ ...table.row(user), [owner]: user.id });
  const put = (user) => request(route, {
    token: user.token, method: 'POST', payload: data(user), merge: table.update,
  });
  for (const user of [a, b]) {
    const inserted = successful(await put(user), `${name} own insert`);
    assert.equal(inserted.length, 1, `${name} own insert count`);
    if (table.duplicate) {
      const duplicate = await put(user);
      assert.ok(duplicate.status === 409 && duplicate.body?.code === '23505', `${name} duplicate accepted`);
      if (name === 'journal_entries') {
        const retry = successful(await request(
          `${route}?client_request_id=eq.${requestId}`, { token: user.token },
        ), 'Reconcile journal retry');
        assert.ok(isDeepStrictEqual(retry, inserted), 'Retry lookup did not return the original owned journal');
      }
    }
  }

  const read = (user) => request(owned(user), { token: user.token });
  const before = successful(await read(b), `${name} B own read`);
  assert.equal(before.length, 1, `${name} B own row count`);
  preservedB.set(name, before);
  const ownA = successful(await request(route, { token: a.token }), `${name} A unfiltered read`);
  assert.equal(ownA.length, 1, `${name} A unfiltered row count`);
  assert.equal(ownA[0][owner] === a.id, true, `${name} wrong owner returned`);
  denied(await request(route), `${name} anonymous unfiltered read`);
  const spoof = data(b);
  if ('client_request_id' in spoof) spoof.client_request_id = randomUUID();
  if ('affirmation' in spoof) spoof.affirmation = 'Another synthetic favorite';
  const change = { ...spoof };
  if (table.update) change.name = 'Unauthorized profile update';
  for (const token of [a.token, anon]) {
    denied(await request(owned(b), { token }), `${name} private read`);
    denied(await request(route, { token, method: 'POST', payload: spoof, merge: table.update }), `${name} foreign insert`);
    denied(await request(owned(b), { token, method: 'PATCH', payload: change }), `${name} foreign update`);
    denied(await request(owned(b), { token, method: 'DELETE' }), `${name} foreign delete`);
  }
  assert.ok(isDeepStrictEqual(successful(await read(b), `${name} B verification`), before), `${name} B row changed`);
  if (table.update) {
    denied(await request(owned(a), {
      token: a.token, method: 'PATCH', payload: { id: b.id },
    }), 'Profile reassignment');
    assert.ok(isDeepStrictEqual(successful(await read(a), 'A profile after reassignment attempt'), ownA));
    const updated = successful(await request(owned(a), {
      token: a.token, method: 'PATCH', payload: { name: 'Updated synthetic profile' },
    }), 'Own profile update');
    assert.equal(updated[0].name, 'Updated synthetic profile');
  }
  if (name === 'journal_entries') {
    const { client_request_id, ...legacy } = data(a);
    const row = successful(await request(route, {
      token: a.token, method: 'POST', payload: legacy,
    }), 'Legacy journal insert');
    assert.equal(row[0].client_request_id, null);
  }
  if (table.delete) {
    const rows = successful(await request(owned(a), { token: a.token, method: 'DELETE' }), `${name} own delete`);
    assert.equal(rows.length, name === 'journal_entries' ? 2 : 1, `${name} own delete count`);
    assert.equal(successful(await read(a), `${name} own read after delete`).length, 0);
    successful(await put(a), `${name} restore synthetic cascade fixture`);
  }
  console.log(`Verified ownership isolation for ${name}`);
}

for (const token of [anon, a.token, b.token]) {
  const legacy = '/rest/v1/journals';
  denied(await request(legacy, { token }), 'Legacy journals read');
  denied(await request(legacy, { token, method: 'POST', payload: {} }), 'Legacy journals insert');
  const result = await request('/rest/v1/rpc/delete_verified_mindfulspace_account', {
    token, method: 'POST', payload: { account_id: b.id },
  });
  denied(result, 'Direct deletion RPC');
}

const deleteAccount = (token, payload) => request('/functions/v1/delete-account', {
  token, method: 'POST', payload,
});
denied(await deleteAccount(anon, { password: a.password }), 'Anonymous deletion');
denied(await deleteAccount('invalid-local-token', { password: a.password }), 'Invalid deletion token');
denied(await deleteAccount(a.token, { password: 'Synthetic wrong password!' }), 'Wrong deletion password');
const injected = await deleteAccount(a.token, { password: a.password, account_id: b.id });
assert.equal(injected.status, 400, 'Unexpected result for a client-selected deletion target');

// Only metadata for a synthetic object in the disposable runner database.
assert.ok(/^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i.test(b.id), 'Expected a synthetic UUID');
execFileSync('docker', [
  'exec', '-i', 'supabase_db_mindfulspace_app',
  'psql', '-X', '-q', '-v', 'ON_ERROR_STOP=1', '-U', 'postgres', '-d', 'postgres',
], {
  input: `
    BEGIN;
    INSERT INTO storage.buckets (id, name) VALUES ('synthetic-deletion-test', 'synthetic-deletion-test');
    INSERT INTO storage.objects (bucket_id, name, owner_id)
      VALUES ('synthetic-deletion-test', 'fixture.txt', '${b.id}');
    COMMIT;
  `,
  stdio: ['pipe', 'ignore', 'ignore'],
  timeout: 15_000,
});
const blocked = await deleteAccount(b.token, { password: b.password });
assert.equal(blocked.status, 502, 'Owned Storage metadata should block account deletion');
successful(await request('/auth/v1/user', { token: b.token }), 'Storage owner survives blocked deletion');
for (const { name, owner = 'user_id' } of tables) {
  const path = `/rest/v1/${name}?${owner}=eq.${a.id}`;
  assert.equal(successful(await request(path, { token: a.token }), `${name} before deletion`).length, 1);
}
const concurrent = await Promise.all([
  deleteAccount(a.token, { password: a.password }),
  deleteAccount(a.token, { password: a.password }),
]);
assert.equal(concurrent.filter((result) => result.status === 200 && result.body?.deleted === true).length,
  1, 'Expected one confirmed deletion');
assert.ok(concurrent.every((result) => [200, 401, 403, 409].includes(result.status)),
  'Unexpected concurrent deletion response');
for (const { name, owner = 'user_id' } of tables) {
  const path = (id) => `/rest/v1/${name}?${owner}=eq.${id}`;
  assert.equal(successful(await request(path(a.id), { token: admin }), `${name} cascade verification`).length, 0);
  const remaining = successful(await request(path(b.id), { token: b.token }), `${name} B after A deletion`);
  assert.ok(isDeepStrictEqual(remaining, preservedB.get(name)), `${name} B changed after deletion`);
}
for (const [grant, payload] of [
  ['password', { email: a.email, password: a.password }],
  ['refresh_token', { refresh_token: a.refreshToken }],
]) {
  const result = await request(`/auth/v1/token?grant_type=${grant}`, { method: 'POST', payload });
  assert.ok([400, 401, 403].includes(result.status), `Deleted account can still use ${grant}`);
}
console.log('Verified isolated account deletion and cascades');
