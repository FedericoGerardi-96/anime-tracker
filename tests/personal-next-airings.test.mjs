import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import ts from 'typescript';
import { parsePersonalNextAirings } from '../src/lib/home-airing.ts';

function personalService(providerRead) {
  const source = ts.transpileModule(fs.readFileSync('src/services/home-personal-schedule.ts', 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  }).outputText;
  const exports = {};
  vm.runInNewContext(source, {
    exports,
    require(name) {
      if (name === 'react') return { cache: (fn) => fn };
      if (name === '@/services/provider-request') return { providerRead };
      if (name === '@/lib/home-airing') return { parsePersonalNextAirings };
      if (['server-only', '@/services/supabase', '@/services/favorites', '@/services/home-public-schedule', '@/services/home-watching'].includes(name)) return {};
      throw new Error(`Unexpected import ${name}`);
    },
  });
  return exports.getPersonalNextAirings;
}

// Answers like AniList: 50 titles per page, only those still airing.
function resultFor(options, airing = () => true) {
  const { query, variables: { ids, page } } = JSON.parse(options.body);
  // AniList charges one unit of quota per root field.
  assert.equal(query.match(/\bPage\(/g).length, 1);
  const matches = ids.filter(airing);
  return { data: { Page: {
    pageInfo: { hasNextPage: matches.length > page * 50 },
    media: matches.slice((page - 1) * 50, page * 50).map((id) => ({
      idMal: id, isAdult: id === 7, season: null, seasonYear: null, title: { romaji: `Anime ${id}` },
      nextAiringEpisode: { airingAt: 2000000000 + id, episode: 2 },
    })),
  } } };
}

test('una biblioteca grande con pocas series en emisión se resuelve con una sola unidad de cuota', async () => {
  let calls = 0;
  const read = personalService(async (_provider, _scope, _url, options) => {
    calls++;
    return resultFor(options, (id) => id % 40 === 0);
  });
  const result = await read(Array.from({ length: 1000 }, (_, i) => i + 1));
  assert.equal(calls, 1);
  assert.equal(result.next.length, 25);
});

test('pagina solo si hace falta, conserva todos los IDs y descarta los inválidos', async () => {
  let calls = 0;
  const read = personalService(async (_provider, _scope, _url, options) => {
    calls++;
    assert.ok(options.next.revalidate > 0);
    return resultFor(options);
  });
  const ids = Array.from({ length: 61 }, (_, i) => i + 1);
  const result = await read([...ids, 1, 0, NaN, -5, 2.5], true);
  assert.equal(calls, 2);
  assert.equal(result.nextUnavailable, false);
  assert.deepEqual(Array.from(result.next, (event) => event.id), ids);
});

test('el orden de la biblioteca no cambia la clave de caché', async () => {
  const bodies = [];
  const read = personalService(async (_provider, _scope, _url, options) => {
    bodies.push(JSON.stringify(JSON.parse(options.body).variables));
    return resultFor(options);
  });
  await read([3, 1, 2]);
  await read([2, 3, 1, 3]);
  assert.equal(bodies[0], bodies[1]);
});

test('los títulos adultos solo se incluyen cuando se piden', async () => {
  const read = personalService(async (_provider, _scope, _url, options) => resultFor(options));
  assert.deepEqual(Array.from((await read([6, 7])).next, (event) => event.id), [6]);
  assert.deepEqual(Array.from((await read([6, 7], true)).next, (event) => event.id), [6, 7]);
});

test('si falla una página se marca incompleto y no se hacen solicitudes posteriores', async () => {
  let calls = 0;
  const read = personalService(async (_provider, _scope, _url, options) => {
    if (++calls === 2) throw new Error('Provider unavailable');
    return resultFor(options);
  });
  const result = await read(Array.from({ length: 170 }, (_, i) => i + 1), true);
  assert.equal(result.nextUnavailable, true);
  assert.equal(result.next.length, 50);
  assert.equal(calls, 2);
});

test('una biblioteca vacía no consulta el proveedor', async () => {
  const read = personalService(() => { throw new Error('Unexpected request'); });
  const result = await read([]);
  assert.equal(result.nextUnavailable, false);
  assert.equal(result.next.length, 0);
});
