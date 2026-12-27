// Lo mínimo de las APIs de Supabase que usa scripts/respaldo.mjs, sobre un Postgres embebido.
export const PLATFORM = `
  create role anon; create role authenticated; create role service_role bypassrls;
  create schema extensions; create schema auth; create schema storage;
  create table auth.users(id uuid primary key default gen_random_uuid(), email text unique, email_confirmed_at timestamptz, raw_user_meta_data jsonb default '{}');
  create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid$$;
  create function auth.role() returns text language sql stable as $$select 'service_role'::text$$;
  create table storage.buckets(id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
  create table storage.objects(id uuid default gen_random_uuid(), bucket_id text, name text);
  alter table storage.objects enable row level security;
  grant usage on schema public, auth to anon, authenticated, service_role;
  grant usage on schema storage to service_role; grant all on all tables in schema storage to service_role;
  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;
`;

export function supabaseOver(db, files = new Map()) {
  const requests = [];
  const all = async (sql, params) => (await db.query(sql, params)).rows;
  const json = (value, status = 200, headers = {}) => new Response(value === null ? null : JSON.stringify(value), { status, headers });
  async function openapi() {
    const columns = await all(`select c.relname, a.attname,
      exists(select 1 from pg_constraint k where k.conrelid=c.oid and k.contype='p' and a.attnum=any(k.conkey)) pk,
      (select format('<fk table=''%s'' column=''%s''/>', f.relname, fa.attname) from pg_constraint k join pg_class f on f.oid=k.confrelid
        join pg_attribute fa on fa.attrelid=f.oid and fa.attnum=k.confkey[1]
        where k.conrelid=c.oid and k.contype='f' and k.conkey[1]=a.attnum and f.relnamespace='public'::regnamespace limit 1) fk
      from pg_class c join pg_attribute a on a.attrelid=c.oid and a.attnum>0 and not a.attisdropped
      where c.relnamespace='public'::regnamespace and c.relkind='r' order by c.relname,a.attnum`);
    const spec = { definitions: {}, paths: {} };
    for (const row of columns) {
      spec.paths[`/${row.relname}`] = { get: {}, post: {} };
      (spec.definitions[row.relname] ??= { properties: {} }).properties[row.attname] = { description: `${row.pk ? '<pk/>' : ''}${row.fk ?? ''}` };
    }
    return spec;
  }
  async function fetcher(input, init = {}) {
    const url = new URL(input), path = decodeURIComponent(url.pathname), method = init.method ?? 'GET';
    const body = typeof init.body === 'string' ? JSON.parse(init.body) : init.body;
    requests.push({ method, path });
    try {
      if (path === '/rest/v1/') return json(await openapi());
      if (path === '/rest/v1/rpc/backup_schema') {
        if (!(await all("select to_regprocedure('public.backup_schema()') is not null as ok"))[0].ok) return json({ code: 'PGRST202', message: 'missing' }, 404);
        await db.exec('set role service_role');
        try { return json((await all('select public.backup_schema() as sql'))[0].sql); } finally { await db.exec('reset role'); }
      }
      if (path === '/auth/v1/admin/users') {
        if (method === 'POST') return json((await all('insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data) values($1,$2,case when $3 then now() end,$4) returning id', [body.id, body.email, body.email_confirm, body.user_metadata]))[0]);
        return json({ users: await all('select id,email,email_confirmed_at,raw_user_meta_data as user_metadata from auth.users') });
      }
      if (path === '/storage/v1/bucket') return json(await all('select id from storage.buckets'));
      if (path.startsWith('/storage/v1/object/list/')) {
        const bucket = path.split('/').at(-1), found = new Map();
        for (const [name, file] of files) {
          if (!name.startsWith(`${bucket}/${body.prefix}`)) continue;
          const [first, ...rest] = name.slice(bucket.length + 1 + body.prefix.length).split('/');
          found.set(first, { name: first, id: rest.length ? null : 'x', metadata: { mimetype: file.type } });
        }
        return json([...found.values()]);
      }
      if (path.startsWith('/storage/v1/object/')) {
        const name = path.slice('/storage/v1/object/'.length);
        if (method === 'GET') return new Response(files.get(name).data);
        files.set(name, { data: Buffer.from(body), type: init.headers['Content-Type'] });
        return json({});
      }
      const table = path.slice('/rest/v1/'.length), q = url.searchParams;
      if (method === 'GET') {
        const total = (await all(`select count(*)::int n from public."${table}"`))[0].n;
        const rows = await all(`select to_jsonb(t) row from public."${table}" t order by ${q.get('order')} limit ${q.get('limit')} offset ${q.get('offset')}`);
        return json(rows.map(item => item.row), 200, { 'content-range': `0-0/${total}` });
      }
      const columns = Object.keys(body[0]).map(name => `"${name}"`), key = q.get('on_conflict').split(',');
      const merge = init.headers.Prefer.includes('merge-duplicates');
      await all(`insert into public."${table}"(${columns}) select ${columns} from jsonb_populate_recordset(null::public."${table}", $1::jsonb)
        on conflict (${key}) do ${merge ? `update set ${columns.map(name => `${name}=excluded.${name}`)}` : 'nothing'}`, [JSON.stringify(body)]);
      return json(null, 201);
    } catch (error) { return json({ code: error.code ?? 'XX000', message: error.message }, 409); }
  }
  return { fetcher, files, requests };
}
