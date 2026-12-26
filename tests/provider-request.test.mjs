import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import ts from 'typescript';

function load(fetch) {
  const exports = {};
  const { outputText } = ts.transpileModule(readFileSync('src/services/provider-request.ts', 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  });
  runInNewContext(outputText, {
    exports, fetch, crypto, AbortSignal, Headers, setTimeout, console: { info() {}, warn() {} }, require: () => ({}),
  });
  return exports.providerRead;
}
const init = (search, extra) => ({ method: 'POST', body: JSON.stringify({ search }), next: { revalidate: 60 }, ...extra });
const url = 'https://provider.test';

test('las lecturas cacheables iguales y simultáneas comparten una sola solicitud', async () => {
  let calls = 0;
  const read = load(async () => { calls++; await new Promise((resolve) => setTimeout(resolve, 5)); return Response.json({ data: calls }); });
  const [first, second] = await Promise.all([read('p', 'a', url, init('naruto')), read('p', 'b', url, init('naruto'))]);
  assert.equal(calls, 1);
  assert.equal(first, second);
  await Promise.all([read('p', 'a', url, init('naruto')), read('p', 'a', url, init('bleach'))]);
  assert.equal(calls, 3);
});

test('no comparte lecturas sin caché ni con credenciales', async () => {
  let calls = 0;
  const read = load(async () => { calls++; return Response.json({ data: 1 }); });
  await Promise.all([1, 2].map(() => read('p', 'a', url, init('x', { next: undefined, cache: 'no-store' }))));
  await Promise.all([1, 2].map(() => read('p', 'a', url, init('x', { headers: { Authorization: 'Bearer t' } }))));
  assert.equal(calls, 4);
});

test('un 429 no se reintenta, llega a todos los que esperaban y no bloquea la próxima lectura', async () => {
  let calls = 0;
  const read = load(async () => ++calls === 1
    ? Response.json({ errors: [{ status: 429 }] }, { status: 429, headers: { 'retry-after': '42' } })
    : Response.json({ data: 1 }));
  const results = await Promise.allSettled([read('p', 'a', url, init('x')), read('p', 'a', url, init('x'))]);
  assert.equal(calls, 1);
  assert.ok(results.every((result) => result.reason.status === 429 && result.reason.retryAfterMs === 42000));
  assert.equal((await read('p', 'a', url, init('x'))).data, 1);
});

test('un reintento tras un fallo temporal conserva la caché; un 200 inválido la evita', async () => {
  for (const [failure, cached] of [[() => new Response('', { status: 503 }), true], [() => new Response('no es json'), false]]) {
    const options = [];
    const read = load(async (_url, request) => { options.push(request); return options.length === 1 ? failure() : Response.json({ data: 1 }); });
    await read('p', 'a', url, init('x'));
    assert.equal(options.length, 2);
    assert.equal(Boolean(options[1].next), cached);
    assert.equal(options[1].cache, cached ? undefined : 'no-store');
  }
});
