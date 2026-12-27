import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { brokenLinks, connect, copiesIn, expired, openSnapshot, restoreOrder, restoreSnapshot, saveSnapshot, takeSnapshot } from '../scripts/respaldo.mjs';
import { PLATFORM, supabaseOver } from './helpers/supabase-pglite.mjs';

const name = day => `AniTrack ${day} 10.00.00.json.gz`;
const folder = t => { const path_ = fs.mkdtempSync(path.join(os.tmpdir(), 'respaldo-')); t.after(() => fs.rmSync(path_, { recursive: true, force: true })); return path_; };

test('conserva 14 días con copia y la primera de cada mes, e ignora archivos ajenos', t => {
  const days = Array.from({ length: 60 }, (_, index) => new Date(Date.UTC(2026, 0, 1 + index)).toISOString().slice(0, 10));
  const gone = expired(days.map(name));
  const kept = days.filter(day => !gone.includes(name(day)));
  assert.deepEqual(kept, ['2026-01-01', '2026-02-01', ...days.slice(-14)]);
  const dir = folder(t);
  fs.writeFileSync(path.join(dir, 'Notas mías.txt'), 'x');
  fs.writeFileSync(path.join(dir, name('2026-01-01')), 'x');
  assert.deepEqual(copiesIn(dir), [name('2026-01-01')]);
});

test('sin Google Drive no crea una carpeta suelta y un archivo roto no se acepta', t => {
  const dir = folder(t);
  assert.throws(() => saveSnapshot({}, path.join(dir, 'no-montado', 'Copias')), /Google Drive/);
  assert.equal(fs.existsSync(path.join(dir, 'no-montado')), false);
  const file = path.join(dir, name('2026-01-01'));
  fs.writeFileSync(file, 'cortado');
  assert.throws(() => openSnapshot(file), /No se pudo leer/);
});

test('ordena las tablas por dependencia y detecta filas huérfanas', () => {
  const tables = { a_items: { links: [{ column: 'list', table: 'lists', target: 'id' }] }, lists: { links: [{ column: 'from', table: 'lists', target: 'id' }] } };
  assert.deepEqual(restoreOrder(tables), ['lists', 'a_items']);
  assert.deepEqual(brokenLinks(tables, { lists: [{ id: 1, from: null }], a_items: [{ list: 1 }, { list: 2 }] }), ['a_items.list: 1']);
});

const modulePath = process.env.PGLITE_MODULE;
const fede = '00000000-0000-0000-0000-000000000001', friend = '00000000-0000-0000-0000-000000000002';
const BASE = `
  create type public.visibility_level as enum ('private', 'public');
  create table public.media(id uuid primary key default gen_random_uuid(), mal_id bigint not null, type text default 'anime', title text not null, image text, format text, status text, total_units integer, genres text[] not null default '{}', score numeric default 0, unique(mal_id, type));
  create table public.profiles(id uuid primary key references auth.users(id) on delete cascade, full_name text not null, library public.visibility_level not null default 'private');
  create table public.favorites(id uuid primary key default gen_random_uuid(), user_id uuid references public.profiles(id), media_id uuid references public.media(id), unique(user_id, media_id));
  create table public.user_media_progress(id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id), media_id uuid not null references public.media(id), status text, current_episode integer default 0, custom_description text, updated_at timestamptz default now(), unique(user_id, media_id));
  create table public.hentai(id uuid primary key default gen_random_uuid(), user_id uuid references public.profiles(id), title text not null, mal_id bigint, type text default 'anime');
  create table public.lists(id uuid primary key default gen_random_uuid(), name text not null, description text, user_id uuid, created_at timestamptz default now(), updated_at timestamptz default now());
  create table public.list_media(id uuid primary key default gen_random_uuid(), list_id uuid references public.lists(id), media_id uuid references public.media(id), created_at timestamptz default now());
  create table public.anilist_connections(user_id uuid primary key references auth.users(id), anilist_user_id bigint, access_token_encrypted text not null);
  create table public.mal_connections(user_id uuid primary key references auth.users(id), mal_user_id bigint, access_token_encrypted text not null);
  create table public.anilist_sync_jobs(id uuid primary key default gen_random_uuid(), state jsonb);
  create function public.new_profile() returns trigger language plpgsql security definer set search_path = '' as $$begin
    insert into public.profiles(id, full_name) values (new.id, 'Sin nombre'); return new; end$$;
  create trigger on_auth_user_created after insert on auth.users for each row execute function public.new_profile();
  alter table public.user_media_progress enable row level security;
  create policy own_progress on public.user_media_progress to authenticated using (user_id = auth.uid());
  revoke all on public.user_media_progress from anon;
`;
const migrations = ['202610280001_library_sync_pending', '202611070001_list_visibility', '202611070002_list_follows_and_copies', '202612270001_backup_schema'];

test('una base perdida se reconstruye igual a partir de una sola copia', { skip: !modulePath }, async t => {
  const { PGlite } = createRequire(import.meta.url)(modulePath);
  const source = new PGlite(), target = new PGlite();
  t.after(async () => { await source.close(); await target.close(); });
  await source.exec(PLATFORM); await source.exec(BASE);
  for (const file of migrations) await source.exec(fs.readFileSync(`supabase/migrations/${file}.sql`, 'utf8'));
  await source.exec(`
    insert into auth.users(id, email, email_confirmed_at) values ('${fede}', 'uno@example.com', now()), ('${friend}', 'dos@example.com', now());
    update public.profiles set full_name = 'Fede', library = 'public' where id = '${fede}';
    insert into public.media(mal_id, title, genres, score) select n, 'Título «' || n || '»', array['Drama', 'a,b"c'], 8.25 from generate_series(1, 1203) n;
    insert into public.favorites(user_id, media_id) select '${fede}', id from public.media;
    insert into public.user_media_progress(user_id, media_id, status, current_episode, custom_description) select '${fede}', id, 'completed', 12, E'línea\\notra' from public.media;
    insert into public.lists(name, user_id, visibility) values ('Compartida', '${fede}', 'link');
    insert into public.lists(name, user_id, copied_from_list_id) select 'Copia', '${friend}', id from public.lists;
    insert into public.list_media(list_id, media_id) select l.id, m.id from public.lists l, public.media m where m.mal_id < 5;
    insert into public.list_follows select '${friend}', id, share_slug from public.lists where share_slug is not null;
    insert into public.library_sync_pending(user_id, provider, account_id, media_type, mal_id, operation) values ('${fede}', 'anilist', 1, 'anime', 1, 'upsert');
    insert into public.anilist_connections values ('${fede}', 1, 'secreto');
    insert into public.anilist_sync_jobs(state) values ('{}');
    insert into storage.buckets values ('fotos', 'fotos', true, 1000, array['image/webp']);`);
  const from = supabaseOver(source, new Map([[`fotos/${fede}/avatar.webp`, { data: Buffer.from([1, 2, 255]), type: 'image/webp' }]]));
  const client = service => connect({ url: 'https://prueba.supabase.co', key: 'sb_secret_prueba', fetcher: service.fetcher });

  const dir = folder(t);
  const saved = saveSnapshot(await takeSnapshot(client(from)), path.join(dir, 'Copias'));
  const snapshot = openSnapshot(saved);
  assert.equal(snapshot.data.media.length, 1203);
  assert.equal(JSON.stringify(snapshot.data).includes('secreto'), false);
  assert.equal('anilist_sync_jobs' in snapshot.data, false);

  await target.exec(PLATFORM); await target.exec(snapshot.schema);
  const to = supabaseOver(target);
  await t.test('el esquema reconstruido es idéntico: políticas, permisos, triggers y funciones', async () => {
    assert.equal((await target.query('select public.backup_schema() s')).rows[0].s, snapshot.schema);
    const access = `select has_table_privilege('anon','public.user_media_progress','select') a, has_function_privilege('authenticated','public.backup_schema()','execute') b, has_column_privilege('authenticated','public.lists','copied_from_list_id','update') c`;
    assert.deepEqual((await target.query(access)).rows[0], { a: false, b: false, c: false });
  });
  await t.test('la vista previa no escribe', async () => {
    const result = await restoreSnapshot(client(to), snapshot);
    assert.equal(result.empty, true); assert.equal(result.users, 2); assert.equal(result.tables.media.faltan, 1203);
    assert.equal(to.requests.some(item => item.method === 'POST' && !item.path.includes('/list/')), false);
  });
  await t.test('vuelven todas las filas, los perfiles, los seguidores y las imágenes', async () => {
    const result = await restoreSnapshot(client(to), snapshot, { apply: true });
    assert.deepEqual(result.problems, []);
    const again = await takeSnapshot(client(to));
    const plain = data => ({ ...data, lists: data.lists.map(row => ({ ...row, share_slug: null })), list_follows: data.list_follows.map(row => ({ ...row, share_slug: null })) });
    assert.deepEqual(plain(again.data), plain(snapshot.data));
    assert.equal(again.data.list_follows[0].share_slug, again.data.lists.find(row => row.name === 'Compartida').share_slug);
    assert.deepEqual(again.files, snapshot.files);
  });

  await t.test('sobre una base en uso recupera lo borrado sin pisar lo nuevo ni reenviar pendientes viejos', async () => {
    await target.exec(`
      delete from public.library_sync_pending;
      delete from public.favorites where media_id in (select id from public.media where mal_id in (10, 11));
      delete from public.user_media_progress where media_id in (select id from public.media where mal_id in (10, 11));
      delete from public.media where mal_id in (10, 11);
      insert into public.media(mal_id, title) values (11, 'Vuelto a agregar');
      insert into public.favorites(user_id, media_id) select '${fede}', id from public.media where mal_id = 11;
      update public.user_media_progress set current_episode = 24 where media_id = (select id from public.media where mal_id = 20);`);
    let copied = false;
    const result = await restoreSnapshot(client(to), snapshot, { apply: true, beforeWrite: async () => { copied = true; } });
    assert.equal(copied, true); assert.equal(result.empty, false);
    const rows = (await target.query(`select m.mal_id::int id, count(distinct m.id)::int media, count(distinct f.id)::int fav, max(p.current_episode) ep from public.media m left join public.favorites f on f.media_id = m.id left join public.user_media_progress p on p.media_id = m.id where m.mal_id in (10, 11, 20) group by 1 order by 1`)).rows;
    assert.deepEqual(rows, [{ id: 10, media: 1, fav: 1, ep: 12 }, { id: 11, media: 1, fav: 1, ep: 12 }, { id: 20, media: 1, fav: 1, ep: 24 }]);
    assert.equal((await target.query('select count(*)::int n from public.library_sync_pending')).rows[0].n, 0);
    // El favorito ya vuelto a agregar choca con el de la copia y se informa.
    assert.equal(result.problems.length, 1); assert.match(result.problems[0], /^favorites/);
    await restoreSnapshot(client(to), snapshot, { apply: true, overwrite: true });
    assert.equal((await target.query('select current_episode e from public.user_media_progress p join public.media m on m.id = p.media_id where m.mal_id = 20')).rows[0].e, 12);
  });
});

test('una lectura cortada o una biblioteca vacía no generan una copia', { skip: !modulePath }, async t => {
  const { PGlite } = createRequire(import.meta.url)(modulePath);
  const db = new PGlite(); t.after(() => db.close());
  await db.exec(PLATFORM); await db.exec(BASE);
  const service = supabaseOver(db);
  const run = fetcher => takeSnapshot(connect({ url: 'https://prueba.supabase.co', key: 'sb_secret_prueba', fetcher }));
  await assert.rejects(run(service.fetcher), /vacía/);
  await db.exec("insert into public.media(mal_id, title) values (1, 'a'), (2, 'b')");
  assert.equal((await run(service.fetcher)).schema, null);
  await assert.rejects(run(async (url, init) => {
    const response = await service.fetcher(url, init);
    if (!url.includes('/media?')) return response;
    return new Response(url.includes('offset=0') ? JSON.stringify((await response.json()).slice(1)) : '[]', { headers: { 'content-range': '0-0/2' } });
  }), /cambió mientras/);
});
