-- Generado por public.backup_schema(). No editar a mano.

-- Para un proyecto de Supabase nuevo y vacío.

begin;

set local check_function_bodies = off;

create extension if not exists pg_stat_statements with schema extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;

create type public.content_type as enum ('doujin', 'anime');
create type public.friendship_status as enum ('pending', 'accepted');
create type public.visibility_level as enum ('public', 'friends', 'private');

create table public.anilist_connections (
  user_id uuid not null,
  anilist_user_id bigint not null,
  anilist_username text not null,
  access_token_encrypted text not null,
  token_expires_at timestamp with time zone not null,
  updated_at timestamp with time zone not null
);

create table public.anilist_sync_jobs (
  id uuid not null,
  user_id uuid not null,
  status text not null,
  state jsonb not null,
  message text not null,
  attempts integer not null,
  next_run_at timestamp with time zone not null,
  updated_at timestamp with time zone not null,
  created_at timestamp with time zone not null,
  provider text not null,
  cancel_requested boolean not null
);

create table public.anilist_sync_worker (
  id boolean not null,
  lease_id uuid,
  lease_until timestamp with time zone not null,
  next_request_at timestamp with time zone not null,
  heartbeat_at timestamp with time zone
);

create table public.characters (
  id uuid not null,
  anilist_id bigint,
  mal_id bigint,
  name text not null,
  normalized_name text not null,
  image_url text,
  japanese_va_name text,
  birthday text,
  source_provider text not null,
  match_confidence smallint not null,
  created_at timestamp with time zone not null,
  updated_at timestamp with time zone not null
);

create table public.favorites (
  id uuid not null,
  user_id uuid,
  media_id uuid,
  created_at timestamp with time zone
);

create table public.friendships (
  id uuid not null,
  requester_id uuid not null,
  addressee_id uuid not null,
  status public.friendship_status not null,
  created_at timestamp with time zone not null,
  responded_at timestamp with time zone,
  updated_at timestamp with time zone not null
);

create table public.hentai (
  id uuid not null,
  user_id uuid,
  title text not null,
  mal_id bigint,
  image text,
  created_at timestamp with time zone,
  type public.content_type,
  description text,
  watch_link text,
  revision uuid not null,
  source_anime text,
  is_original boolean not null,
  tags text[] not null
);

create table public.library_sync_pending (
  user_id uuid not null,
  provider text not null,
  account_id bigint not null,
  media_type text not null,
  mal_id bigint not null,
  operation text not null,
  status text not null,
  progress integer not null,
  favorite_only boolean not null,
  revision uuid not null,
  updated_at timestamp with time zone not null
);

create table public.list_follows (
  user_id uuid not null,
  list_id uuid not null,
  share_slug text not null,
  created_at timestamp with time zone not null
);

create table public.list_media (
  id uuid not null,
  list_id uuid,
  media_id uuid,
  created_at timestamp with time zone
);

create table public.lists (
  id uuid not null,
  name text not null,
  description text,
  user_id uuid,
  created_at timestamp with time zone,
  updated_at timestamp with time zone,
  visibility text not null,
  share_slug text,
  copied_from_list_id uuid
);

create table public.mal_connections (
  user_id uuid not null,
  mal_user_id bigint not null,
  mal_username text not null,
  mal_avatar_url text,
  access_token_encrypted text not null,
  refresh_token_encrypted text not null,
  token_expires_at timestamp with time zone not null,
  status text not null,
  last_synced_at timestamp with time zone,
  created_at timestamp with time zone not null,
  updated_at timestamp with time zone not null
);

create table public.media (
  id uuid not null,
  title text not null,
  mal_id bigint not null,
  type text,
  image text,
  season text,
  day text,
  created_at timestamp with time zone,
  score numeric,
  year integer,
  genres text[] not null,
  format text,
  status text,
  total_units integer,
  related_reading jsonb not null,
  related_reading_checked_at timestamp with time zone,
  title_english text,
  title_romaji text
);

create table public.profile_avatars (
  id uuid not null,
  collection_title text not null,
  name text not null,
  image_url text not null,
  sort_order integer not null,
  active boolean not null,
  created_at timestamp with time zone not null
);

create table public.profile_highlights (
  id uuid not null,
  user_id uuid not null,
  category text not null,
  external_id bigint not null,
  title text not null,
  subtitle text,
  image_url text,
  "position" smallint not null,
  created_at timestamp with time zone not null,
  updated_at timestamp with time zone not null,
  provider text not null,
  character_id uuid
);

create table public.profile_privacy (
  user_id uuid not null,
  library_favorites_visibility public.visibility_level not null,
  featured_anime_visibility public.visibility_level not null,
  featured_manga_visibility public.visibility_level not null,
  featured_characters_visibility public.visibility_level not null,
  updated_at timestamp with time zone not null
);

create table public.profiles (
  id uuid not null,
  full_name text not null,
  avatar text,
  is_active boolean,
  roles text[],
  updated_at timestamp with time zone,
  show_h_content boolean not null,
  username text not null,
  bio text,
  discoverable boolean not null,
  allow_friend_requests boolean not null
);

create table public.user_media_progress (
  id uuid not null,
  user_id uuid not null,
  media_id uuid not null,
  status text,
  current_episode integer,
  updated_at timestamp with time zone,
  custom_description text,
  custom_tags text[] not null,
  watch_link text
);

CREATE OR REPLACE FUNCTION public.backup_schema()
 RETURNS text
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  parts text[] := array[
    '-- Generado por public.backup_schema(). No editar a mano.',
    '-- Para un proyecto de Supabase nuevo y vacío.',
    'begin;',
    'set local check_function_bodies = off;'
  ];
  piece text;
begin
  -- Extensiones
  select string_agg(format('create extension if not exists %I with schema %I;', e.extname, n.nspname), E'\n' order by e.extname)
    into piece from pg_catalog.pg_extension e join pg_catalog.pg_namespace n on n.oid = e.extnamespace
    where n.nspname in ('public', 'extensions');
  parts := parts || piece;

  -- Tipos enumerados
  select string_agg(format('create type public.%I as enum (%s);', t.typname,
      (select string_agg(quote_literal(v.enumlabel), ', ' order by v.enumsortorder) from pg_catalog.pg_enum v where v.enumtypid = t.oid)), E'\n' order by t.typname)
    into piece from pg_catalog.pg_type t
    where t.typnamespace = 'public'::regnamespace and t.typtype = 'e'
      and not exists (select 1 from pg_catalog.pg_depend d where d.classid = 'pg_catalog.pg_type'::regclass and d.objid = t.oid and d.deptype = 'e');
  parts := parts || piece;

  -- Secuencias propias (las de columnas identity se crean con la tabla)
  select string_agg(format('create sequence public.%I;', c.relname), E'\n' order by c.relname)
    into piece from pg_catalog.pg_class c
    where c.relnamespace = 'public'::regnamespace and c.relkind = 'S'
      and not exists (select 1 from pg_catalog.pg_depend d where d.classid = 'pg_catalog.pg_class'::regclass and d.objid = c.oid and d.deptype in ('i', 'e'));
  parts := parts || piece;

  -- Tablas, sin valores por defecto: pueden usar funciones que todavía no existen
  select string_agg(format(E'create table public.%I (\n%s\n);', c.relname, (
      select string_agg('  ' || quote_ident(a.attname) || ' ' || pg_catalog.format_type(a.atttypid, a.atttypmod)
        || case when a.attidentity = 'a' then ' generated always as identity'
                when a.attidentity = 'd' then ' generated by default as identity'
                when a.attgenerated = 's' then ' generated always as (' || pg_catalog.pg_get_expr(d.adbin, d.adrelid) || ') stored'
                else '' end
        || case when a.attnotnull then ' not null' else '' end, E',\n' order by a.attnum)
      from pg_catalog.pg_attribute a left join pg_catalog.pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
      where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped)), E'\n\n' order by c.relname)
    into piece from pg_catalog.pg_class c
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
      and not exists (select 1 from pg_catalog.pg_depend d where d.classid = 'pg_catalog.pg_class'::regclass and d.objid = c.oid and d.deptype = 'e');
  parts := parts || piece;

  -- Funciones
  select string_agg(pg_catalog.pg_get_functiondef(p.oid) || ';', E'\n\n' order by p.proname, p.oid)
    into piece from pg_catalog.pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind in ('f', 'p')
      and not exists (select 1 from pg_catalog.pg_depend d where d.classid = 'pg_catalog.pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e');
  parts := parts || piece;

  -- Valores por defecto
  select string_agg(format('alter table public.%I alter column %I set default %s;', c.relname, a.attname, pg_catalog.pg_get_expr(d.adbin, d.adrelid)), E'\n' order by c.relname, a.attnum)
    into piece from pg_catalog.pg_attrdef d
    join pg_catalog.pg_class c on c.oid = d.adrelid
    join pg_catalog.pg_attribute a on a.attrelid = d.adrelid and a.attnum = d.adnum
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and a.attgenerated = '';
  parts := parts || piece;

  -- Restricciones: las claves foráneas van últimas
  select string_agg(format('alter table public.%I add constraint %I %s;', c.relname, k.conname, pg_catalog.pg_get_constraintdef(k.oid)), E'\n'
      order by case k.contype when 'p' then 0 when 'u' then 1 when 'f' then 3 else 2 end, c.relname, k.conname)
    into piece from pg_catalog.pg_constraint k join pg_catalog.pg_class c on c.oid = k.conrelid
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and k.contype in ('p', 'u', 'c', 'f', 'x');
  parts := parts || piece;

  -- Índices que no pertenecen a una restricción
  select string_agg(pg_catalog.pg_get_indexdef(i.indexrelid) || ';', E'\n' order by c.relname, i.indexrelid)
    into piece from pg_catalog.pg_index i join pg_catalog.pg_class c on c.oid = i.indrelid
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
      and not exists (select 1 from pg_catalog.pg_constraint k where k.conindid = i.indexrelid and k.contype in ('p', 'u', 'x'));
  parts := parts || piece;

  -- Vistas
  select string_agg(format(E'create view public.%I%s as\n%s', c.relname,
      case when c.reloptions is null then '' else ' with (' || array_to_string(c.reloptions, ', ') || ')' end,
      pg_catalog.pg_get_viewdef(c.oid)), E'\n\n' order by c.oid)
    into piece from pg_catalog.pg_class c
    where c.relnamespace = 'public'::regnamespace and c.relkind = 'v'
      and not exists (select 1 from pg_catalog.pg_depend d where d.classid = 'pg_catalog.pg_class'::regclass and d.objid = c.oid and d.deptype = 'e');
  parts := parts || piece;

  -- Triggers propios, incluidos los que crean el perfil desde auth.users
  select string_agg(pg_catalog.pg_get_triggerdef(t.oid) || ';', E'\n' order by c.relname, t.tgname)
    into piece from pg_catalog.pg_trigger t
    join pg_catalog.pg_class c on c.oid = t.tgrelid
    join pg_catalog.pg_proc p on p.oid = t.tgfoid
    where not t.tgisinternal and (c.relnamespace = 'public'::regnamespace or p.pronamespace = 'public'::regnamespace);
  parts := parts || piece;

  -- RLS y políticas
  select string_agg(format('alter table public.%I enable row level security;', c.relname)
      || case when c.relforcerowsecurity then format(E'\nalter table public.%I force row level security;', c.relname) else '' end, E'\n' order by c.relname)
    into piece from pg_catalog.pg_class c
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and c.relrowsecurity;
  parts := parts || piece;

  -- Los archivos se restauran aparte; acá va el lugar donde se guardan, antes de sus políticas
  if to_regclass('storage.buckets') is not null then
    execute $q$select string_agg(format('insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values (%L, %L, %L, %L, %L) on conflict (id) do nothing;',
      id, name, public, file_size_limit, allowed_mime_types), E'\n' order by id) from storage.buckets$q$ into piece;
    parts := parts || piece;
  end if;

  select string_agg(format('create policy %I on %I.%I as %s for %s to %s', p.policyname, p.schemaname, p.tablename, p.permissive, p.cmd,
        (select string_agg(case when r = 'public' then 'public' else quote_ident(r::text) end, ', ') from unnest(p.roles) r))
      || coalesce(' using (' || p.qual || ')', '') || coalesce(' with check (' || p.with_check || ')', '') || ';', E'\n' order by p.schemaname, p.tablename, p.policyname)
    into piece from pg_catalog.pg_policies p where p.schemaname in ('public', 'storage');
  parts := parts || piece;

  -- Permisos: primero se quitan los que Supabase da por defecto
  select string_agg(format('revoke all on public.%I from public, anon, authenticated, service_role;', c.relname), E'\n' order by c.relname)
    into piece from pg_catalog.pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v');
  parts := parts || piece;
  select string_agg(format('grant %s on public.%I to %s;', g.privileges, g.relname, g.grantee), E'\n' order by g.relname, g.grantee)
    into piece from (
      select c.relname, string_agg(distinct lower(x.privilege_type), ', ') as privileges,
        case when x.grantee = 0 then 'public' else quote_ident(pg_catalog.pg_get_userbyid(x.grantee)) end as grantee
      from pg_catalog.pg_class c cross join lateral pg_catalog.aclexplode(c.relacl) x
      where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v')
        and (x.grantee = 0 or pg_catalog.pg_get_userbyid(x.grantee) in ('anon', 'authenticated', 'service_role'))
      group by c.relname, x.grantee) g;
  parts := parts || piece;
  select string_agg(format('grant %s (%s) on public.%I to %s;', g.privilege, g.columns, g.relname, g.grantee), E'\n' order by g.relname, g.grantee, g.privilege)
    into piece from (
      select c.relname, lower(x.privilege_type) as privilege, string_agg(quote_ident(a.attname), ', ' order by a.attnum) as columns,
        case when x.grantee = 0 then 'public' else quote_ident(pg_catalog.pg_get_userbyid(x.grantee)) end as grantee
      from pg_catalog.pg_class c join pg_catalog.pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
      cross join lateral pg_catalog.aclexplode(a.attacl) x
      where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v')
        and (x.grantee = 0 or pg_catalog.pg_get_userbyid(x.grantee) in ('anon', 'authenticated', 'service_role'))
      group by c.relname, x.privilege_type, x.grantee) g;
  parts := parts || piece;
  select string_agg(format('revoke all on routine %s from public, anon, authenticated, service_role;', p.oid::regprocedure)
      || coalesce((select format(E'\ngrant execute on routine %s to %s;', p.oid::regprocedure,
          string_agg(case when x.grantee = 0 then 'public' else quote_ident(pg_catalog.pg_get_userbyid(x.grantee)) end, ', ' order by x.grantee))
        from pg_catalog.aclexplode(coalesce(p.proacl, pg_catalog.acldefault('f', p.proowner))) x
        where x.grantee = 0 or pg_catalog.pg_get_userbyid(x.grantee) in ('anon', 'authenticated', 'service_role')), ''), E'\n' order by p.proname, p.oid)
    into piece from pg_catalog.pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind in ('f', 'p')
      and not exists (select 1 from pg_catalog.pg_depend d where d.classid = 'pg_catalog.pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e');
  parts := parts || piece;

  parts := parts || array['notify pgrst, ''reload schema'';', 'commit;'];
  return array_to_string(array_remove(parts, null), E'\n\n') || E'\n';
end $function$
;

CREATE OR REPLACE FUNCTION public.can_view_profile_content(owner_id uuid, visibility public.visibility_level, viewer_id uuid DEFAULT auth.uid())
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
select owner_id = viewer_id or visibility = 'public' or (visibility = 'friends' and public.is_friend(owner_id, viewer_id)); $function$
;

CREATE OR REPLACE FUNCTION public.capture_library_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  row_data jsonb; uid uuid; mid uuid; external_id bigint; kind text;
  desired_status text := 'plan_to_watch'; desired_progress integer := 0;
  action text := 'upsert'; only_favorite boolean := false;
begin
  -- Remote imports use service_role: never echo those changes back to providers.
  if auth.role() is distinct from 'authenticated' then return null; end if;
  row_data := case when TG_OP = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
  uid := (row_data->>'user_id')::uuid;
  if uid is distinct from auth.uid() then raise exception 'Invalid library owner'; end if;
  if TG_TABLE_NAME = 'hentai' then
    external_id := (row_data->>'mal_id')::bigint;
    kind := case when row_data->>'type' = 'anime' then 'anime' else 'manga' end;
    only_favorite := true;
  else
    mid := (row_data->>'media_id')::uuid;
    select m.mal_id, m.type into external_id, kind from public.media m where m.id = mid;
    if TG_TABLE_NAME = 'user_media_progress' then
      if TG_OP = 'UPDATE' and new.status is not distinct from old.status and new.current_episode is not distinct from old.current_episode then return null; end if;
      desired_status := coalesce(row_data->>'status', 'plan_to_watch');
      desired_progress := coalesce((row_data->>'current_episode')::integer, 0);
      only_favorite := TG_OP = 'INSERT' and desired_status = 'plan_to_watch' and desired_progress = 0;
    else
      only_favorite := true;
      select coalesce(p.status, 'plan_to_watch'), coalesce(p.current_episode, 0) into desired_status, desired_progress
      from public.user_media_progress p where p.user_id = uid and p.media_id = mid;
    end if;
  end if;
  if external_id is null or external_id <= 0 or kind not in ('anime','manga') then return null; end if;
  if TG_OP = 'DELETE' then action := 'delete'; end if;
  insert into public.library_sync_pending (user_id,provider,account_id,media_type,mal_id,operation,status,progress,favorite_only)
  select uid, c.provider, c.account_id, kind, external_id, action, coalesce(desired_status,'plan_to_watch'), coalesce(desired_progress,0), only_favorite
  from (
    select 'anilist'::text provider, a.anilist_user_id::bigint account_id from public.anilist_connections a where a.user_id = uid
    union all
    select 'myanimelist', m.mal_user_id::bigint from public.mal_connections m where m.user_id = uid
  ) c
  on conflict (user_id,provider,media_type,mal_id) do update set
    account_id = excluded.account_id, operation = excluded.operation, status = excluded.status,
    progress = excluded.progress, favorite_only = excluded.favorite_only,
    revision = gen_random_uuid(), updated_at = now();
  return null;
end $function$
;

CREATE OR REPLACE FUNCTION public.claim_anilist_sync_step(p_lease uuid)
 RETURNS SETOF public.anilist_sync_jobs
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_job public.anilist_sync_jobs;
begin
  perform 1 from public.anilist_sync_worker where id = true for update;
  update public.anilist_sync_worker set heartbeat_at = now() where id = true;
  if exists(select 1 from public.anilist_sync_worker where lease_until > now()) then return; end if;
  -- Cancellation doesn't consume provider quota; finish it even during a rate-limit wait.
  select * into v_job from public.anilist_sync_jobs
    where status in ('queued','running') and cancel_requested order by created_at limit 1 for update;
  if not found then
    if exists(select 1 from public.anilist_sync_worker where next_request_at > now()) then return; end if;
    select * into v_job from public.anilist_sync_jobs where status in ('queued','running') and next_run_at <= now()
      order by next_run_at, created_at limit 1 for update;
    if not found then return; end if;
  end if;
  update public.anilist_sync_worker set lease_id = p_lease, lease_until = now() + interval '90 seconds' where id = true;
  update public.anilist_sync_jobs set status = 'running', updated_at = now() where id = v_job.id returning * into v_job;
  return next v_job;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.copy_shared_list(p_share_slug text, p_copy_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  recipient uuid := auth.uid();
  source record;
  copy_id uuid;
begin
  if recipient is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_copy_id is null then
    raise exception 'Copy ID required' using errcode = '22023';
  end if;

  select l.id, l.name, l.description into source
  from public.lists l
  where p_share_slug ~ '^[0-9a-f]{32}$' and l.share_slug = p_share_slug
    and l.visibility in ('link', 'public') and l.user_id <> recipient
  for share;
  if not found then
    raise exception 'Shared list unavailable' using errcode = 'P0002';
  end if;

  insert into public.lists (id, user_id, name, description, visibility, copied_from_list_id)
  values (p_copy_id, recipient, source.name || ' (copia)', source.description, 'private', source.id)
  on conflict (id) do nothing
  returning id into copy_id;

  if copy_id is null then
    if exists (
      select 1 from public.lists l where l.id = p_copy_id
        and l.user_id = recipient and l.copied_from_list_id = source.id
    ) then
      return p_copy_id;
    end if;
    raise exception 'Copy ID unavailable' using errcode = '23505';
  end if;

  -- Preserve the shared view's order, including ties in source timestamps.
  insert into public.list_media (list_id, media_id, created_at)
  select copy_id, lm.media_id, statement_timestamp() -
    (row_number() over (order by lm.created_at desc nulls last, lm.id) - 1) * interval '1 microsecond'
  from public.list_media lm
  join public.media m on m.id = lm.media_id
  where lm.list_id = source.id;

  return copy_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.finish_anilist_sync_step(p_lease uuid, p_job uuid, p_state jsonb, p_status text, p_message text, p_delay_ms integer, p_attempts integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_cancel boolean; v_delay integer; v_provider text;
begin
  perform 1 from public.anilist_sync_worker where id = true and lease_id = p_lease and lease_until > now() for update;
  if not found then raise exception 'Worker lease expired'; end if;
  -- The in-flight step may finish, but never revive a cancelled job.
  select cancel_requested, provider into v_cancel, v_provider from public.anilist_sync_jobs where id = p_job for update;
  v_delay := greatest(p_delay_ms, case when v_provider = 'myanimelist' then 500 else 3500 end);
  update public.anilist_sync_jobs set state = p_state,
    status = case when v_cancel then 'cancelled' else p_status end,
    message = case when v_cancel then 'Sincronización cancelada. Se conservó todo lo ya sincronizado.' else p_message end,
    attempts = p_attempts, updated_at = now(), next_run_at = now() + make_interval(secs => v_delay::double precision / 1000)
    where id = p_job;
  update public.anilist_sync_worker set lease_id = null, lease_until = now(),
    next_request_at = greatest(next_request_at, now() + make_interval(secs => v_delay::double precision / 1000)) where id = true;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.follow_shared_list(p_share_slug text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  follower uuid := auth.uid();
  source_id uuid;
begin
  if follower is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  -- Serialize authorization with a concurrent visibility change.
  select l.id into source_id
  from public.lists l
  where p_share_slug ~ '^[0-9a-f]{32}$' and l.share_slug = p_share_slug
    and l.visibility in ('link', 'public') and l.user_id <> follower
  for share;
  if not found then
    raise exception 'Shared list unavailable' using errcode = 'P0002';
  end if;

  insert into public.list_follows as f (user_id, list_id, share_slug)
  values (follower, source_id, p_share_slug)
  on conflict (user_id, list_id) do update
    set share_slug = excluded.share_slug, created_at = now()
    where f.share_slug <> excluded.share_slug;

  return source_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.get_hentai_filter_options()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'sources', public.get_hentai_source_animes(),
    'tags', coalesce(array_agg(labels.label order by labels.label), array[]::text[])
  )
  from (
    select distinct t.label
    from public.hentai h
    cross join lateral unnest(h.tags) as t(label)
    where h.user_id = (select auth.uid())
  ) labels;
$function$
;

CREATE OR REPLACE FUNCTION public.get_hentai_source_animes()
 RETURNS text[]
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce(array_agg(sources.source_anime order by lower(sources.source_anime), sources.source_anime), array[]::text[])
  from (
    select distinct h.source_anime from public.hentai h
    where h.user_id = (select auth.uid()) and h.source_anime is not null
  ) sources;
$function$
;

CREATE OR REPLACE FUNCTION public.get_my_favorites_page(p_options jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_page integer := greatest(1, least(1000000, coalesce((p_options->>'page')::integer, 1)));
  v_size integer := greatest(1, least(100, coalesce((p_options->>'pageSize')::integer, 15)));
  v_query text := public.normalize_favorite_search(p_options->>'query');
  v_words text[];
  v_tags text[];
  v_type text := nullif(p_options->>'mediaType', '');
  v_sort text := coalesce(p_options->>'sortBy', '');
  v_asc boolean := coalesce(p_options->>'sortDirection' = 'asc', false);
  v_result jsonb;
begin
  if v_user is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  v_words := case when v_query = '' then array[]::text[] else string_to_array(v_query, ' ') end;
  select coalesce(array_agg(value), array[]::text[]) into v_tags
    from jsonb_array_elements_text(coalesce(p_options->'tags', '[]'::jsonb));

  with library as materialized (
    select f.id, f.created_at, m.title, m.score, m.year, m.type::text as media_type,
      m.genres, m.format, m.status::text as catalog_status, m.season,
      p.status::text as personal_status, p.custom_tags,
      public.normalize_favorite_search(m.title) as title_search,
      public.normalize_favorite_search(concat_ws(' ', p.custom_description, array_to_string(p.custom_tags, ' '))) as metadata_search,
      jsonb_build_object(
        'id', f.id,
        'media', jsonb_build_object('id', m.id, 'mal_id', m.mal_id, 'title', m.title,
          'type', m.type, 'image', m.image, 'season', m.season, 'year', m.year,
          'genres', m.genres, 'format', m.format, 'status', m.status,
          'total_units', m.total_units, 'score', m.score),
        'user_metadata', case when p.media_id is null then null else jsonb_build_object(
          'media_id', p.media_id, 'custom_description', p.custom_description,
          'watch_link', p.watch_link, 'custom_tags', p.custom_tags) end,
        'progress', case when p.media_id is null then null else jsonb_build_object(
          'status', p.status, 'current_episode', p.current_episode) end
      ) as item
    from public.favorites f
    join public.media m on m.id = f.media_id
    left join public.user_media_progress p on p.media_id = f.media_id and p.user_id = v_user
    where f.user_id = v_user
  ), filtered as materialized (
    select * from library l
    where (v_type is null or l.media_type = v_type)
      -- Preserve existing search: all words in title OR all in description/tags.
      and (not exists (select 1 from unnest(v_words) w where strpos(l.title_search, w) = 0)
        or not exists (select 1 from unnest(v_words) w where strpos(l.metadata_search, w) = 0))
      and (nullif(p_options->>'genre', '') is null or p_options->>'genre' = any(l.genres))
      and (nullif(p_options->>'year', '') is null or l.year = (p_options->>'year')::integer)
      and (nullif(p_options->>'season', '') is null or l.season = p_options->>'season')
      and (nullif(p_options->>'format', '') is null or l.format = p_options->>'format')
      and (nullif(p_options->>'minScore', '') is null or l.score >= (p_options->>'minScore')::numeric)
      and (coalesce(p_options->>'status', '') in ('', 'All Statuses') or l.personal_status = p_options->>'status')
      and (cardinality(v_tags) = 0 or l.custom_tags && v_tags)
      and (nullif(p_options->>'catalogStatus', '') is null or l.catalog_status = any(
        case p_options->>'catalogStatus'
          when 'RELEASING' then array['RELEASING','currently_airing','currently_publishing']
          when 'FINISHED' then array['FINISHED','finished_airing','finished']
          when 'NOT_YET_RELEASED' then array['NOT_YET_RELEASED','not_yet_aired','not_yet_published']
          when 'HIATUS' then array['HIATUS','on_hiatus']
          when 'CANCELLED' then array['CANCELLED','discontinued']
          else array[p_options->>'catalogStatus'] end))
  ), ordered as (
    select item, row_number() over (order by
      case when v_sort = 'Title' and v_asc then title end asc nulls last,
      case when v_sort = 'Title' and not v_asc then title end desc nulls last,
      case when v_sort = 'Score' and v_asc then score end asc nulls last,
      case when v_sort = 'Score' and not v_asc then score end desc nulls last,
      case when v_sort = 'Year' and v_asc then year end asc nulls last,
      case when v_sort = 'Year' and not v_asc then year end desc nulls last,
      case when v_sort not in ('Title','Score','Year') and v_asc then created_at end asc,
      case when v_sort not in ('Title','Score','Year') and not v_asc then created_at end desc,
      id asc
    ) as position from filtered
  ), page_items as (
    select * from ordered where position > (v_page - 1) * v_size and position <= v_page * v_size
  )
  select jsonb_build_object(
    'favorites', coalesce((select jsonb_agg(item order by position) from page_items), '[]'::jsonb),
    'totalCount', (select count(*) from filtered),
    'totalPages', (select ceil(count(*)::numeric / v_size)::integer from filtered),
    'facets', jsonb_build_object(
      'tags', coalesce((select jsonb_agg(tag order by tag) from
        (select distinct unnest(custom_tags) as tag from library where v_type is null or media_type = v_type) t where tag is not null), '[]'::jsonb),
      'genres', coalesce((select jsonb_agg(genre order by genre) from
        (select distinct unnest(genres) as genre from library) g where genre is not null), '[]'::jsonb),
      'years', coalesce((select jsonb_agg(year order by year desc) from
        (select distinct year from library where year is not null) y), '[]'::jsonb),
      'formats', coalesce((select jsonb_agg(format order by format) from
        (select distinct format from library where format is not null and format <> '') f), '[]'::jsonb)
    )
  ) into v_result;
  return v_result;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.get_my_followed_lists(p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS TABLE(list_id uuid, followed_at timestamp with time zone, name text, owner_id uuid, share_slug text, total_count bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select f.list_id, f.created_at, l.name, l.user_id, l.share_slug,
    case when l.id is not null then (select count(*) from public.list_media lm where lm.list_id = l.id) end
  from public.list_follows f
  left join public.lists l on l.id = f.list_id and l.share_slug = f.share_slug
    and l.visibility in ('link', 'public')
  where f.user_id = (select auth.uid())
  order by f.created_at desc, f.list_id
  limit greatest(1, least(coalesce(p_limit, 50), 100))
  offset greatest(0, least(coalesce(p_offset, 0), 1000000));
$function$
;

CREATE OR REPLACE FUNCTION public.get_my_lists_page(p_options jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  v_user uuid := auth.uid();
  v_page integer := greatest(1, least(1000000, coalesce((p_options->>'page')::integer, 1)));
  v_size integer := greatest(1, least(100, coalesce((p_options->>'pageSize')::integer, 18)));
  v_query text := public.normalize_favorite_search(p_options->>'query');
  v_words text[];
  v_tags text[];
  v_type text := nullif(p_options->>'mediaType', '');
  v_sort text := coalesce(p_options->>'sortBy', '');
  v_asc boolean := coalesce(p_options->>'sortDirection' = 'asc', false);
  v_result jsonb;
  v_tab text := coalesce(p_options->>'tab', 'watching');
  v_list uuid := case when p_options->>'tab' = 'custom_lists' then nullif(p_options->>'listId', '')::uuid end;
  v_selected jsonb := null;
  v_empty jsonb := '{"items":[],"lists":[],"selectedList":null,"totalCount":0,"totalPages":0,"facets":{"tags":[],"genres":[],"years":[],"formats":[]}}'::jsonb;
begin
  if v_user is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  v_words := case when v_query = '' then array[]::text[] else string_to_array(v_query, ' ') end;
  select coalesce(array_agg(value), array[]::text[]) into v_tags
    from jsonb_array_elements_text(coalesce(p_options->'tags', '[]'::jsonb));

  if v_tab not in ('watching','completed','plan_to_watch','on_hold','dropped','custom_lists') then
    raise exception 'Invalid tab' using errcode = '22023';
  end if;
  if v_tab = 'custom_lists' and v_list is null then
    with folders as materialized (
      select l.id, l.name, l.description, l.created_at from public.lists l
      where l.user_id = v_user and not exists (
        select 1 from unnest(v_words) w where strpos(public.normalize_favorite_search(concat_ws(' ', l.name, l.description)), w) = 0
      )
    ), visible as (
      select id,name,description,created_at from folders order by created_at desc, id asc limit v_size offset (v_page-1)*v_size
    )
    select v_empty || jsonb_build_object(
      'lists', coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name,'description',description) order by created_at desc,id asc) from visible),'[]'::jsonb),
      'totalCount',(select count(*) from folders),'totalPages',(select ceil(count(*)::numeric/v_size)::integer from folders)
    ) into v_result;
    return v_result;
  end if;
  if v_list is not null then
    select jsonb_build_object('id',id,'name',name,'description',description) into v_selected
      from public.lists where id = v_list and user_id = v_user;
    if v_selected is null then return v_empty; end if;
  end if;

  with source as (
    select p.id::text as id, p.media_id, p.updated_at as created_at
      from public.user_media_progress p where p.user_id = v_user and v_tab <> 'custom_lists' and p.status::text = v_tab
    union all
    select lm.id::text, lm.media_id, coalesce(p.updated_at,lm.created_at)
      from public.list_media lm
      join public.lists own on own.id = lm.list_id and own.user_id = v_user
      left join public.user_media_progress p on p.media_id = lm.media_id and p.user_id = v_user
      where v_tab = 'custom_lists' and lm.list_id = v_list
  ), library as materialized (
    select f.id, f.created_at, m.title, m.score, m.year, m.type::text as media_type,
      m.genres, m.format, m.status::text as catalog_status, m.season,
      p.status::text as personal_status, p.custom_tags,
      public.normalize_favorite_search(concat_ws(' ', m.title, p.custom_description, array_to_string(m.genres,' '), array_to_string(p.custom_tags, ' '))) as search_text,
      jsonb_build_object(
        'id', f.id,
        'media', jsonb_build_object('id', m.id, 'mal_id', m.mal_id, 'title', m.title,
          'type', m.type, 'image', m.image, 'season', m.season, 'year', m.year,
          'genres', m.genres, 'format', m.format, 'status', m.status,
          'total_units', m.total_units, 'score', m.score),
        'status', p.status, 'current_episode', p.current_episode,
        'custom_description', p.custom_description, 'custom_tags', p.custom_tags,
        'updated_at', p.updated_at, 'created_at', f.created_at
      ) as item
    from source f
    join public.media m on m.id = f.media_id
    left join public.user_media_progress p on p.media_id = f.media_id and p.user_id = v_user

  ), filtered as materialized (
    select * from library l
    where (v_type is null or l.media_type = v_type)
      and not exists (select 1 from unnest(v_words) w where strpos(l.search_text,w) = 0)
      and (nullif(p_options->>'genre', '') is null or p_options->>'genre' = any(l.genres))
      and (nullif(p_options->>'year', '') is null or l.year = (p_options->>'year')::integer)
      and (nullif(p_options->>'season', '') is null or l.season = p_options->>'season')
      and (nullif(p_options->>'format', '') is null or l.format = p_options->>'format')
      and (nullif(p_options->>'minScore', '') is null or l.score >= (p_options->>'minScore')::numeric)
      and (cardinality(v_tags) = 0 or l.custom_tags && v_tags)
      and (nullif(p_options->>'catalogStatus', '') is null or l.catalog_status = any(
        case p_options->>'catalogStatus'
          when 'RELEASING' then array['RELEASING','currently_airing','currently_publishing']
          when 'FINISHED' then array['FINISHED','finished_airing','finished']
          when 'NOT_YET_RELEASED' then array['NOT_YET_RELEASED','not_yet_aired','not_yet_published']
          when 'HIATUS' then array['HIATUS','on_hiatus']
          when 'CANCELLED' then array['CANCELLED','discontinued']
          else array[p_options->>'catalogStatus'] end))
  ), ordered as (
    select item, row_number() over (order by
      case when v_sort = 'Title' and v_asc then title end asc nulls last,
      case when v_sort = 'Title' and not v_asc then title end desc nulls last,
      case when v_sort = 'Score' and v_asc then coalesce(score,0) end asc nulls last,
      case when v_sort = 'Score' and not v_asc then coalesce(score,0) end desc nulls last,
      case when v_sort = 'Year' and v_asc then coalesce(year,0) end asc nulls last,
      case when v_sort = 'Year' and not v_asc then coalesce(year,0) end desc nulls last,
      case when v_sort not in ('Title','Score','Year') and v_asc then created_at end asc,
      case when v_sort not in ('Title','Score','Year') and not v_asc then created_at end desc,
      id asc
    ) as position from filtered
  ), page_items as (
    select * from ordered where position > (v_page - 1) * v_size and position <= v_page * v_size
  )
  select jsonb_build_object(
    'selectedList', v_selected, 'lists', '[]'::jsonb,
    'items', coalesce((select jsonb_agg(item order by position) from page_items), '[]'::jsonb),
    'totalCount', (select count(*) from filtered),
    'totalPages', (select ceil(count(*)::numeric / v_size)::integer from filtered),
    'facets', jsonb_build_object(
      'tags', coalesce((select jsonb_agg(tag order by tag) from
        (select distinct unnest(custom_tags) as tag from library) t where tag is not null), '[]'::jsonb),
      'genres', coalesce((select jsonb_agg(genre order by genre) from
        (select distinct unnest(genres) as genre from library) g where genre is not null), '[]'::jsonb),
      'years', coalesce((select jsonb_agg(year order by year desc) from
        (select distinct year from library where year is not null) y), '[]'::jsonb),
      'formats', coalesce((select jsonb_agg(format order by format) from
        (select distinct format from library where format is not null and format <> '') f), '[]'::jsonb)
    )
  ) into v_result;
  return v_result;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.get_my_social_connections()
 RETURNS TABLE(friendship_id uuid, user_id uuid, username text, full_name text, avatar text, status public.friendship_status, direction text, created_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
select f.id, other.id, other.username, other.full_name, other.avatar, f.status,
case when f.status = 'accepted' then 'friend' when f.requester_id = auth.uid() then 'sent' else 'received' end, f.created_at
from public.friendships f join public.profiles other on other.id = case when f.requester_id = auth.uid() then f.addressee_id else f.requester_id end
where auth.uid() is not null and (f.requester_id = auth.uid() or f.addressee_id = auth.uid())
order by case when f.status = 'pending' and f.addressee_id = auth.uid() then 0 when f.status = 'pending' then 1 else 2 end, f.created_at desc; $function$
;

CREATE OR REPLACE FUNCTION public.get_profile_image_versions(profile_ids uuid[])
 RETURNS TABLE(profile_id uuid, kind text, revision text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select requested.id, slot.kind, coalesce(object.version, object.updated_at::text)
  from (select distinct unnest(profile_ids[1:25]) as id) requested
  cross join (values ('avatar'), ('cover')) as slot(kind)
  join storage.objects object on object.bucket_id = 'anitrack-profile-images'
    and object.name = requested.id::text || '/' || slot.kind || '.webp';
$function$
;

CREATE OR REPLACE FUNCTION public.get_shared_list(p_share_slug text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'id', l.id, 'name', l.name, 'description', l.description,
    'user_id', l.user_id, 'visibility', l.visibility, 'share_slug', l.share_slug,
    'total_count', (select count(*) from public.list_media lm where lm.list_id = l.id),
    'items', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', item.id, 'created_at', item.created_at,
        'media', jsonb_build_object('id', item.media_id, 'mal_id', item.mal_id,
          'title', item.title, 'image', item.image, 'type', item.type,
          'format', item.format, 'status', item.status, 'total_units', item.total_units, 'score', item.score)
      ) order by item.created_at desc nulls last, item.id)
      from (
        select lm.id, lm.created_at, m.id as media_id, m.mal_id, m.title, m.image,
          m.type, m.format, m.status, m.total_units, m.score
        from public.list_media lm join public.media m on m.id = lm.media_id
        where lm.list_id = l.id
        order by lm.created_at desc nulls last, lm.id
        limit greatest(1, least(coalesce(p_limit, 50), 100))
        offset greatest(0, least(coalesce(p_offset, 0), 1000000))
      ) item
    ), '[]'::jsonb)
  )
  from public.lists l
  where p_share_slug ~ '^[0-9a-f]{32}$' and l.share_slug = p_share_slug
    and l.visibility in ('link', 'public');
$function$
;

CREATE OR REPLACE FUNCTION public.get_social_profile(profile_username text)
 RETURNS TABLE(id uuid, username text, full_name text, avatar text, bio text, relationship text, friendship_id uuid, can_view_library boolean, can_view_featured_anime boolean, can_view_featured_manga boolean, can_view_featured_characters boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select p.id, p.username, p.full_name, p.avatar, p.bio,
    case
      when p.id = auth.uid() then 'self'
      when f.status = 'accepted' then 'friends'
      when f.status = 'pending' and f.requester_id = auth.uid() then 'request_sent'
      when f.status = 'pending' and f.addressee_id = auth.uid() then 'request_received'
      else 'none'
    end,
    f.id,
    public.can_view_profile_content(p.id, pp.library_favorites_visibility),
    public.can_view_profile_content(p.id, pp.featured_anime_visibility),
    public.can_view_profile_content(p.id, pp.featured_manga_visibility),
    public.can_view_profile_content(p.id, pp.featured_characters_visibility)
  from public.profiles p
  join public.profile_privacy pp on pp.user_id = p.id
  left join public.friendships f
    on auth.uid() is not null and (
      (f.requester_id = auth.uid() and f.addressee_id = p.id)
      or (f.addressee_id = auth.uid() and f.requester_id = p.id)
    )
  where lower(p.username) = lower(btrim(profile_username))
    and (p.discoverable = true or p.id = auth.uid())
  limit 1;
$function$
;

CREATE OR REPLACE FUNCTION public.get_visible_profile_anime_summary(target_user_id uuid, profile_username text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with allowed as (
    select target_user_id as id
    where target_user_id = (select auth.uid())
      or exists (
        select 1 from public.get_social_profile(profile_username) profile
        join public.profile_privacy privacy on privacy.user_id = profile.id
        where profile.id = target_user_id and profile.can_view_library is true
          and (privacy.library_favorites_visibility = 'public'
            or (privacy.library_favorites_visibility = 'friends' and profile.relationship = 'friends'))
      )
  ), progress as (
    select p.id, p.status, p.updated_at, greatest(p.current_episode, 0) as current_episode,
      m.mal_id, m.title, m.image, m.total_units, m.season, m.year, m.genres
    from allowed a join public.user_media_progress p on p.user_id = a.id
    join public.media m on m.id = p.media_id and m.type = 'anime'
  ), current_period as (
    select extract(year from local_now) as year,
      (array['winter', 'spring', 'summer', 'fall'])[extract(quarter from local_now)::int] as season
    from (select current_timestamp at time zone 'America/Argentina/Buenos_Aires' as local_now) local_time
  )
  select jsonb_build_object(
    'completed', (select count(*) from progress where status = 'completed'),
    'episodes', (select coalesce(sum(current_episode), 0) from progress),
    'genres', coalesce((
      select jsonb_agg(jsonb_build_object('name', g.name, 'count', g.total)
        order by g.total desc, g.name collate "C")
      from (
        select btrim(genre) as name, count(distinct p.id) as total
        from progress p cross join lateral unnest(p.genres) genre
        where (p.current_episode > 0 or p.status = 'completed') and btrim(genre) <> ''
        group by btrim(genre)
        order by total desc, btrim(genre) collate "C"
        limit 5
      ) g
    ), '[]'::jsonb),
    'watching', coalesce((
      select jsonb_agg(jsonb_build_object('mal_id', w.mal_id, 'title', w.title,
        'image', w.image, 'total_units', w.total_units, 'current_episode', w.current_episode)
        order by w.in_season desc, w.updated_at desc nulls last, w.id)
      from (
        select p.*, coalesce(lower(p.season::text) = c.season and p.year = c.year, false) as in_season
        from progress p cross join current_period c
        where p.status = 'watching' and p.mal_id > 0
        order by in_season desc, p.updated_at desc nulls last, p.id
        limit 3
      ) w
    ), '[]'::jsonb)
  ) from allowed;
$function$
;

CREATE OR REPLACE FUNCTION public.get_visible_profile_favorites(target_user_id uuid, page_number integer DEFAULT 1, page_size integer DEFAULT 20)
 RETURNS TABLE(favorite_id uuid, favorite_created_at timestamp with time zone, media_id uuid, mal_id integer, title text, media_type text, image text, release_year integer, media_format text, score numeric, total_count bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select
    f.id, f.created_at, m.id, m.mal_id, m.title, m.type, m.image,
    m.year, m.format, m.score::numeric, count(*) over()
  from public.favorites f
  join public.media m on m.id = f.media_id
  join public.profile_privacy pp on pp.user_id = f.user_id
  join public.profiles p on p.id = f.user_id
  where f.user_id = target_user_id
    and (p.discoverable = true or p.id = auth.uid())
    and public.can_view_profile_content(f.user_id, pp.library_favorites_visibility)
  order by f.created_at desc
  limit least(greatest(page_size, 1), 50)
  offset ((greatest(page_number, 1) - 1) * least(greatest(page_size, 1), 50));
$function$
;

CREATE OR REPLACE FUNCTION public.get_visible_profile_highlights(target_user_id uuid)
 RETURNS TABLE(id uuid, category text, external_id bigint, title text, subtitle text, image_url text, highlight_position smallint, provider text, anilist_id bigint, mal_id bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select
    h.id,
    h.category,
    h.external_id,
    h.title,
    h.subtitle,
    h.image_url,
    h.position,
    h.provider,
    character.anilist_id,
    character.mal_id
  from public.profile_highlights h
  join public.profile_privacy pp on pp.user_id = h.user_id
  join public.profiles p on p.id = h.user_id
  left join public.characters character on character.id = h.character_id
  where h.user_id = target_user_id
    and (p.discoverable = true or p.id = auth.uid())
    and public.can_view_profile_content(
      h.user_id,
      case h.category
        when 'anime' then pp.featured_anime_visibility
        when 'manga' then pp.featured_manga_visibility
        else pp.featured_characters_visibility
      end
    )
  order by h.category, h.position;
$function$
;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  INSERT INTO public.profiles (id, full_name, avatar)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'username', NEW.email),
    COALESCE(NEW.raw_user_meta_data->>'avatar_url', 'https://res.cloudinary.com/do3n04ysn/image/upload/v1692600735/anime-app/gw87wdnbncrslkemdxe4.png')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.initialize_profile_privacy()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin insert into public.profile_privacy (user_id) values (new.id) on conflict (user_id) do nothing; return new; end; $function$
;

CREATE OR REPLACE FUNCTION public.is_friend(first_user uuid, second_user uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
select first_user = second_user or exists (select 1 from public.friendships f where f.status = 'accepted' and ((f.requester_id = first_user and f.addressee_id = second_user) or (f.requester_id = second_user and f.addressee_id = first_user))); $function$
;

CREATE OR REPLACE FUNCTION public.library_sync_next_delay()
 RETURNS integer
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce((select greatest(500, least(60000,
    extract(epoch from (greatest(w.lease_until,
      case when j.cancel_requested then now() else greatest(j.next_run_at, w.next_request_at) end
    ) - now())) * 1000))::integer
    from public.anilist_sync_jobs j cross join public.anilist_sync_worker w
    where j.status in ('queued','running') and w.id = true
    order by greatest(w.lease_until,
      case when j.cancel_requested then now() else greatest(j.next_run_at, w.next_request_at) end)
    limit 1), 60000);
$function$
;

CREATE OR REPLACE FUNCTION public.manage_list_share_slug()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.visibility = 'private' then
    new.share_slug := null;
  elsif tg_op = 'INSERT' then
    new.share_slug := replace(pg_catalog.gen_random_uuid()::text, '-', '');
  elsif old.share_slug is null then
    new.share_slug := replace(pg_catalog.gen_random_uuid()::text, '-', '');
  else
    new.share_slug := old.share_slug;
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.normalize_favorite_search(value text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE PARALLEL SAFE
 SET search_path TO ''
AS $function$
  select trim(regexp_replace(lower(regexp_replace(normalize(coalesce(value, ''), NFD), U&'[\0300-\036f]', '', 'g')), '[^a-z0-9]+', ' ', 'g'));
$function$
;

CREATE OR REPLACE FUNCTION public.notify_library_sync_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Ignore claim/heartbeat timestamp changes. Send no library snapshots or credentials.
  if TG_OP = 'UPDATE' then
    if new.state = old.state and new.status = old.status
      and new.message is not distinct from old.message
      and new.cancel_requested = old.cancel_requested and new.attempts = old.attempts then
      return new;
    end if;
  end if;
  perform realtime.send(jsonb_build_object('id', new.id), 'changed', 'library-sync:' || new.user_id::text, true);
  if TG_OP = 'INSERT' then
    perform realtime.send('{}'::jsonb, 'wake', 'library-sync:worker', true);
  elsif new.cancel_requested and not old.cancel_requested then
    perform realtime.send('{}'::jsonb, 'wake', 'library-sync:worker', true);
  end if;
  return new;
exception when others then
  -- A transport outage must not roll back queue progress. Recovery sweeps reconcile it.
  raise warning 'Library sync notification unavailable';
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.refresh_hentai_revision()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  new.revision := gen_random_uuid();
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.remove_friendship(friendship_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin delete from public.friendships where id = friendship_id and (requester_id = auth.uid() or addressee_id = auth.uid()); if not found then raise exception 'Friendship not found'; end if; end; $function$
;

CREATE OR REPLACE FUNCTION public.respond_friend_request(request_id uuid, accept_request boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
if not exists (select 1 from public.friendships where id = request_id and addressee_id = auth.uid() and status = 'pending') then raise exception 'Friend request not found'; end if;
if accept_request then update public.friendships set status = 'accepted', responded_at = now(), updated_at = now() where id = request_id;
else delete from public.friendships where id = request_id; end if; end; $function$
;

CREATE OR REPLACE FUNCTION public.save_profile_highlights(payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  if jsonb_typeof(payload) <> 'array' or jsonb_array_length(payload) > 30 then
    raise exception 'Invalid highlights payload';
  end if;

  delete from public.profile_highlights where user_id = auth.uid();
  insert into public.profile_highlights
    (user_id, category, external_id, title, subtitle, image_url, position, updated_at)
  select
    auth.uid(), item->>'category', (item->>'external_id')::bigint,
    item->>'title', nullif(item->>'subtitle', ''), nullif(item->>'image_url', ''),
    (item->>'position')::smallint, now()
  from jsonb_array_elements(payload) as item;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.save_profile_highlights_v3(payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if auth.uid() is null then
    raise exception 'No autorizado';
  end if;

  delete from public.profile_highlights where user_id = auth.uid();

  insert into public.profile_highlights
    (user_id, category, external_id, title, subtitle, image_url, position, provider, character_id)
  select
    auth.uid(),
    item->>'category',
    (item->>'external_id')::bigint,
    item->>'title',
    nullif(item->>'subtitle', ''),
    nullif(item->>'image_url', ''),
    (item->>'position')::smallint,
    coalesce(nullif(item->>'provider', ''), 'anilist'),
    nullif(item->>'character_id', '')::uuid
  from jsonb_array_elements(payload) item;

  delete from public.characters character
  where not exists (
    select 1 from public.profile_highlights highlight
    where highlight.character_id = character.id
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.search_profiles(search_term text, result_limit integer DEFAULT 10)
 RETURNS TABLE(id uuid, username text, full_name text, avatar text, bio text, relationship text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
select p.id, p.username, p.full_name, p.avatar, p.bio,
case when f.status = 'accepted' then 'friends' when f.status = 'pending' and f.requester_id = auth.uid() then 'request_sent' when f.status = 'pending' then 'request_received' else 'none' end
from public.profiles p left join public.friendships f on (f.requester_id = auth.uid() and f.addressee_id = p.id) or (f.addressee_id = auth.uid() and f.requester_id = p.id)
where auth.uid() is not null and p.id <> auth.uid() and p.discoverable and length(btrim(search_term)) >= 2
and (lower(p.username) like lower(btrim(search_term)) || '%' or coalesce(p.full_name, '') ilike '%' || btrim(search_term) || '%')
order by case when lower(p.username) = lower(btrim(search_term)) then 0 else 1 end, p.username
limit least(greatest(result_limit, 1), 20); $function$
;

CREATE OR REPLACE FUNCTION public.send_friend_request(target_user_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare new_id uuid; begin
if auth.uid() is null then raise exception 'Not authenticated'; end if;
if target_user_id = auth.uid() then raise exception 'You cannot add yourself'; end if;
if not exists (select 1 from public.profiles where id = target_user_id and discoverable and allow_friend_requests) then raise exception 'This user is not accepting friend requests'; end if;
insert into public.friendships (requester_id, addressee_id) values (auth.uid(), target_user_id) returning id into new_id; return new_id;
exception when unique_violation then raise exception 'A relationship with this user already exists'; end; $function$
;

CREATE OR REPLACE FUNCTION public.set_my_profile_avatar(avatar_id uuid DEFAULT NULL::uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  selected_url text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  if avatar_id is null then
    selected_url := '/avatars/default-blonde.jpg';
  elsif avatar_id = '00000000-0000-4000-8000-000000000001'::uuid then
    selected_url := '/avatars/default-male.jpg';
  elsif avatar_id = '00000000-0000-4000-8000-000000000002'::uuid then
    selected_url := '/avatars/default-guinea-pig.jpg';
  else
    select image_url into selected_url
    from public.profile_avatars
    where id = avatar_id and active;
    if selected_url is null then
      raise exception 'Avatar is not available';
    end if;
  end if;

  update public.profiles
  set avatar = selected_url
  where id = auth.uid();

  if not found then
    raise exception 'Profile not found';
  end if;

  return selected_url;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.update_profile_privacy(library_visibility public.visibility_level, anime_visibility public.visibility_level, manga_visibility public.visibility_level, characters_visibility public.visibility_level)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin insert into public.profile_privacy values (auth.uid(), library_visibility, anime_visibility, manga_visibility, characters_visibility, now())
on conflict (user_id) do update set library_favorites_visibility = excluded.library_favorites_visibility, featured_anime_visibility = excluded.featured_anime_visibility, featured_manga_visibility = excluded.featured_manga_visibility, featured_characters_visibility = excluded.featured_characters_visibility, updated_at = now(); end; $function$
;

CREATE OR REPLACE FUNCTION public.update_social_profile(new_username text, new_bio text, new_discoverable boolean, new_allow_friend_requests boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare clean_username text := btrim(new_username);
begin
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  if clean_username !~ '^[A-Za-z0-9_]{3,30}$' then
    raise exception 'Username must contain 3 to 30 letters, numbers or underscores';
  end if;
  update public.profiles set
    username = clean_username,
    bio = nullif(left(btrim(new_bio), 300), ''),
    discoverable = new_discoverable,
    allow_friend_requests = new_allow_friend_requests,
    updated_at = now()
  where id = auth.uid();
exception when unique_violation then
  raise exception 'That username is already in use';
end;
$function$
;

alter table public.anilist_connections alter column updated_at set default now();
alter table public.anilist_sync_jobs alter column id set default gen_random_uuid();
alter table public.anilist_sync_jobs alter column status set default 'queued'::text;
alter table public.anilist_sync_jobs alter column message set default 'Sincronización en cola'::text;
alter table public.anilist_sync_jobs alter column attempts set default 0;
alter table public.anilist_sync_jobs alter column next_run_at set default now();
alter table public.anilist_sync_jobs alter column updated_at set default now();
alter table public.anilist_sync_jobs alter column created_at set default now();
alter table public.anilist_sync_jobs alter column provider set default 'anilist'::text;
alter table public.anilist_sync_jobs alter column cancel_requested set default false;
alter table public.anilist_sync_worker alter column id set default true;
alter table public.anilist_sync_worker alter column lease_until set default now();
alter table public.anilist_sync_worker alter column next_request_at set default now();
alter table public.characters alter column id set default gen_random_uuid();
alter table public.characters alter column source_provider set default 'anilist'::text;
alter table public.characters alter column match_confidence set default 0;
alter table public.characters alter column created_at set default now();
alter table public.characters alter column updated_at set default now();
alter table public.favorites alter column id set default gen_random_uuid();
alter table public.favorites alter column created_at set default now();
alter table public.friendships alter column id set default gen_random_uuid();
alter table public.friendships alter column status set default 'pending'::public.friendship_status;
alter table public.friendships alter column created_at set default now();
alter table public.friendships alter column updated_at set default now();
alter table public.hentai alter column id set default gen_random_uuid();
alter table public.hentai alter column created_at set default now();
alter table public.hentai alter column type set default 'anime'::public.content_type;
alter table public.hentai alter column revision set default gen_random_uuid();
alter table public.hentai alter column is_original set default false;
alter table public.hentai alter column tags set default '{}'::text[];
alter table public.library_sync_pending alter column status set default 'plan_to_watch'::text;
alter table public.library_sync_pending alter column progress set default 0;
alter table public.library_sync_pending alter column favorite_only set default false;
alter table public.library_sync_pending alter column revision set default gen_random_uuid();
alter table public.library_sync_pending alter column updated_at set default now();
alter table public.list_follows alter column created_at set default now();
alter table public.list_media alter column id set default gen_random_uuid();
alter table public.list_media alter column created_at set default now();
alter table public.lists alter column id set default gen_random_uuid();
alter table public.lists alter column created_at set default now();
alter table public.lists alter column updated_at set default now();
alter table public.lists alter column visibility set default 'private'::text;
alter table public.mal_connections alter column status set default 'active'::text;
alter table public.mal_connections alter column created_at set default now();
alter table public.mal_connections alter column updated_at set default now();
alter table public.media alter column id set default gen_random_uuid();
alter table public.media alter column type set default 'anime'::text;
alter table public.media alter column image set default 'https://example.com/default-image.jpg'::text;
alter table public.media alter column created_at set default now();
alter table public.media alter column score set default 0;
alter table public.media alter column genres set default '{}'::text[];
alter table public.media alter column related_reading set default '[]'::jsonb;
alter table public.profile_avatars alter column id set default gen_random_uuid();
alter table public.profile_avatars alter column sort_order set default 0;
alter table public.profile_avatars alter column active set default true;
alter table public.profile_avatars alter column created_at set default now();
alter table public.profile_highlights alter column id set default gen_random_uuid();
alter table public.profile_highlights alter column created_at set default now();
alter table public.profile_highlights alter column updated_at set default now();
alter table public.profile_highlights alter column provider set default 'anilist'::text;
alter table public.profile_privacy alter column library_favorites_visibility set default 'private'::public.visibility_level;
alter table public.profile_privacy alter column featured_anime_visibility set default 'public'::public.visibility_level;
alter table public.profile_privacy alter column featured_manga_visibility set default 'public'::public.visibility_level;
alter table public.profile_privacy alter column featured_characters_visibility set default 'public'::public.visibility_level;
alter table public.profile_privacy alter column updated_at set default now();
alter table public.profiles alter column avatar set default 'https://res.cloudinary.com/do3n04ysn/image/upload/v1692600735/anime-app/gw87wdnbncrslkemdxe4.png'::text;
alter table public.profiles alter column is_active set default true;
alter table public.profiles alter column roles set default '{user}'::text[];
alter table public.profiles alter column updated_at set default now();
alter table public.profiles alter column show_h_content set default false;
alter table public.profiles alter column username set default ('user_'::text || SUBSTRING(replace((gen_random_uuid())::text, '-'::text, ''::text) FROM 1 FOR 12));
alter table public.profiles alter column discoverable set default true;
alter table public.profiles alter column allow_friend_requests set default true;
alter table public.user_media_progress alter column id set default extensions.uuid_generate_v4();
alter table public.user_media_progress alter column current_episode set default 0;
alter table public.user_media_progress alter column updated_at set default now();
alter table public.user_media_progress alter column custom_tags set default '{}'::text[];

alter table public.anilist_connections add constraint anilist_connections_pkey PRIMARY KEY (user_id);
alter table public.anilist_sync_jobs add constraint anilist_sync_jobs_pkey PRIMARY KEY (id);
alter table public.anilist_sync_worker add constraint anilist_sync_worker_pkey PRIMARY KEY (id);
alter table public.characters add constraint characters_pkey PRIMARY KEY (id);
alter table public.favorites add constraint favorites_pkey PRIMARY KEY (id);
alter table public.friendships add constraint friendships_pkey PRIMARY KEY (id);
alter table public.hentai add constraint hentai_pkey PRIMARY KEY (id);
alter table public.library_sync_pending add constraint library_sync_pending_pkey PRIMARY KEY (user_id, provider, media_type, mal_id);
alter table public.list_follows add constraint list_follows_pkey PRIMARY KEY (user_id, list_id);
alter table public.list_media add constraint list_media_pkey PRIMARY KEY (id);
alter table public.lists add constraint lists_pkey PRIMARY KEY (id);
alter table public.mal_connections add constraint mal_connections_pkey PRIMARY KEY (user_id);
alter table public.media add constraint media_pkey PRIMARY KEY (id);
alter table public.profile_avatars add constraint profile_avatars_pkey PRIMARY KEY (id);
alter table public.profile_highlights add constraint profile_highlights_pkey PRIMARY KEY (id);
alter table public.profile_privacy add constraint profile_privacy_pkey PRIMARY KEY (user_id);
alter table public.profiles add constraint profiles_pkey PRIMARY KEY (id);
alter table public.user_media_progress add constraint user_anime_progress_pkey PRIMARY KEY (id);
alter table public.favorites add constraint favorites_user_id_media_id_key UNIQUE (user_id, media_id);
alter table public.hentai add constraint hentai_mal_id_key UNIQUE (mal_id);
alter table public.list_media add constraint list_media_list_id_media_id_key UNIQUE (list_id, media_id);
alter table public.lists add constraint lists_share_slug_key UNIQUE (share_slug);
alter table public.mal_connections add constraint mal_connections_mal_user_id_key UNIQUE (mal_user_id);
alter table public.profile_highlights add constraint profile_highlights_user_id_category_external_id_key UNIQUE (user_id, category, external_id);
alter table public.profile_highlights add constraint profile_highlights_user_id_category_position_key UNIQUE (user_id, category, "position");
alter table public.user_media_progress add constraint user_anime_progress_user_id_media_id_key UNIQUE (user_id, media_id);
alter table public.anilist_sync_jobs add constraint anilist_sync_jobs_provider_check CHECK ((provider = ANY (ARRAY['anilist'::text, 'myanimelist'::text])));
alter table public.anilist_sync_jobs add constraint anilist_sync_jobs_status_check CHECK ((status = ANY (ARRAY['queued'::text, 'running'::text, 'complete'::text, 'error'::text, 'cancelled'::text])));
alter table public.anilist_sync_worker add constraint anilist_sync_worker_id_check CHECK (id);
alter table public.characters add constraint characters_check CHECK (((anilist_id IS NOT NULL) OR (mal_id IS NOT NULL)));
alter table public.characters add constraint characters_match_confidence_check CHECK (((match_confidence >= 0) AND (match_confidence <= 100)));
alter table public.characters add constraint characters_source_provider_check CHECK ((source_provider = ANY (ARRAY['anilist'::text, 'myanimelist'::text])));
alter table public.friendships add constraint friendships_check CHECK ((requester_id <> addressee_id));
alter table public.hentai add constraint hentai_source_anime_valid CHECK ((((source_anime IS NULL) OR (((char_length(source_anime) >= 1) AND (char_length(source_anime) <= 200)) AND (source_anime = btrim(source_anime)))) AND (NOT (is_original AND (source_anime IS NOT NULL)))));
alter table public.hentai add constraint hentai_tags_valid CHECK (
CASE
    WHEN (COALESCE(array_ndims(tags), 1) > 1) THEN false
    ELSE ((cardinality(tags) <= 30) AND (array_position(tags, NULL::text) IS NULL))
END);
alter table public.library_sync_pending add constraint library_sync_pending_mal_id_check CHECK ((mal_id > 0));
alter table public.library_sync_pending add constraint library_sync_pending_media_type_check CHECK ((media_type = ANY (ARRAY['anime'::text, 'manga'::text])));
alter table public.library_sync_pending add constraint library_sync_pending_operation_check CHECK ((operation = ANY (ARRAY['upsert'::text, 'delete'::text])));
alter table public.library_sync_pending add constraint library_sync_pending_progress_check CHECK ((progress >= 0));
alter table public.library_sync_pending add constraint library_sync_pending_provider_check CHECK ((provider = ANY (ARRAY['anilist'::text, 'myanimelist'::text])));
alter table public.list_follows add constraint list_follows_share_slug_check CHECK ((share_slug ~ '^[0-9a-f]{32}$'::text));
alter table public.lists add constraint lists_share_slug_check CHECK ((((visibility = 'private'::text) AND (share_slug IS NULL)) OR ((visibility = ANY (ARRAY['link'::text, 'public'::text])) AND (share_slug IS NOT NULL) AND (share_slug ~ '^[0-9a-f]{32}$'::text))));
alter table public.lists add constraint lists_visibility_check CHECK ((visibility = ANY (ARRAY['private'::text, 'link'::text, 'public'::text])));
alter table public.mal_connections add constraint mal_connections_status_check CHECK ((status = ANY (ARRAY['active'::text, 'reconnect_required'::text])));
alter table public.media add constraint media_related_reading_is_array CHECK ((jsonb_typeof(related_reading) = 'array'::text));
alter table public.media add constraint media_type_check CHECK ((type = ANY (ARRAY['anime'::text, 'manga'::text])));
alter table public.profile_avatars add constraint profile_avatars_collection_title_check CHECK (((length(btrim(collection_title)) >= 1) AND (length(btrim(collection_title)) <= 80)));
alter table public.profile_avatars add constraint profile_avatars_image_url_check CHECK ((image_url ~ '^https://[^[:space:]]+$'::text));
alter table public.profile_avatars add constraint profile_avatars_name_check CHECK (((length(btrim(name)) >= 1) AND (length(btrim(name)) <= 80)));
alter table public.profile_highlights add constraint profile_highlights_category_check CHECK ((category = ANY (ARRAY['anime'::text, 'manga'::text, 'character'::text])));
alter table public.profile_highlights add constraint profile_highlights_position_check CHECK ((("position" >= 0) AND ("position" <= 9)));
alter table public.profiles add constraint profiles_username_format_check CHECK ((username ~ '^[A-Za-z0-9_]{3,30}$'::text));
alter table public.user_media_progress add constraint user_anime_progress_status_check CHECK ((status = ANY (ARRAY['watching'::text, 'completed'::text, 'on_hold'::text, 'dropped'::text, 'plan_to_watch'::text])));
alter table public.anilist_connections add constraint anilist_connections_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.anilist_sync_jobs add constraint anilist_sync_jobs_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.favorites add constraint favorites_media_id_fkey FOREIGN KEY (media_id) REFERENCES public.media(id) ON DELETE CASCADE;
alter table public.favorites add constraint favorites_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
alter table public.friendships add constraint friendships_addressee_id_fkey FOREIGN KEY (addressee_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
alter table public.friendships add constraint friendships_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
alter table public.hentai add constraint hentai_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
alter table public.library_sync_pending add constraint library_sync_pending_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.list_follows add constraint list_follows_list_id_fkey FOREIGN KEY (list_id) REFERENCES public.lists(id) ON DELETE CASCADE;
alter table public.list_follows add constraint list_follows_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.list_media add constraint list_media_list_id_fkey FOREIGN KEY (list_id) REFERENCES public.lists(id) ON DELETE CASCADE;
alter table public.list_media add constraint list_media_media_id_fkey FOREIGN KEY (media_id) REFERENCES public.media(id) ON DELETE CASCADE;
alter table public.lists add constraint lists_copied_from_list_id_fkey FOREIGN KEY (copied_from_list_id) REFERENCES public.lists(id) ON DELETE SET NULL;
alter table public.lists add constraint lists_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.mal_connections add constraint mal_connections_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.profile_highlights add constraint profile_highlights_character_id_fkey FOREIGN KEY (character_id) REFERENCES public.characters(id) ON DELETE SET NULL;
alter table public.profile_highlights add constraint profile_highlights_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.profile_privacy add constraint profile_privacy_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.user_media_progress add constraint user_anime_progress_media_id_fkey FOREIGN KEY (media_id) REFERENCES public.media(id) ON DELETE CASCADE;
alter table public.user_media_progress add constraint user_anime_progress_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id);

CREATE UNIQUE INDEX anilist_sync_one_active_user ON public.anilist_sync_jobs USING btree (user_id) WHERE (status = ANY (ARRAY['queued'::text, 'running'::text]));
CREATE INDEX anilist_sync_due ON public.anilist_sync_jobs USING btree (next_run_at) WHERE (status = ANY (ARRAY['queued'::text, 'running'::text]));
CREATE UNIQUE INDEX characters_anilist_id_key ON public.characters USING btree (anilist_id) WHERE (anilist_id IS NOT NULL);
CREATE UNIQUE INDEX characters_mal_id_key ON public.characters USING btree (mal_id) WHERE (mal_id IS NOT NULL);
CREATE UNIQUE INDEX friendships_unique_pair_key ON public.friendships USING btree (LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id));
CREATE INDEX friendships_requester_status_idx ON public.friendships USING btree (requester_id, status);
CREATE INDEX friendships_addressee_status_idx ON public.friendships USING btree (addressee_id, status);
CREATE INDEX hentai_user_source_anime_idx ON public.hentai USING btree (user_id, source_anime) WHERE (source_anime IS NOT NULL);
CREATE INDEX hentai_tags_gin_idx ON public.hentai USING gin (tags);
CREATE INDEX list_follows_list_id_idx ON public.list_follows USING btree (list_id);
CREATE INDEX list_follows_user_created_idx ON public.list_follows USING btree (user_id, created_at DESC, list_id);
CREATE INDEX list_media_list_id_idx ON public.list_media USING btree (list_id);
CREATE INDEX lists_public_profile_idx ON public.lists USING btree (user_id, created_at DESC, id) WHERE (visibility = 'public'::text);
CREATE INDEX lists_copied_from_idx ON public.lists USING btree (copied_from_list_id) WHERE (copied_from_list_id IS NOT NULL);
CREATE UNIQUE INDEX media_mal_id_type_key ON public.media USING btree (mal_id, type);
CREATE INDEX media_year_idx ON public.media USING btree (year);
CREATE INDEX media_status_idx ON public.media USING btree (status);
CREATE INDEX media_format_idx ON public.media USING btree (format);
CREATE INDEX media_season_idx ON public.media USING btree (season);
CREATE INDEX media_genres_gin_idx ON public.media USING gin (genres);
CREATE INDEX profile_avatars_active_order_idx ON public.profile_avatars USING btree (collection_title, sort_order, name) WHERE active;
CREATE INDEX profile_highlights_user_idx ON public.profile_highlights USING btree (user_id, category, "position");
CREATE INDEX profile_highlights_character_id_idx ON public.profile_highlights USING btree (character_id) WHERE (character_id IS NOT NULL);
CREATE UNIQUE INDEX profiles_username_lower_key ON public.profiles USING btree (lower(username));
CREATE INDEX profiles_username_search_idx ON public.profiles USING btree (lower(username) text_pattern_ops) WHERE (discoverable = true);

CREATE TRIGGER library_sync_changed AFTER INSERT OR UPDATE ON public.anilist_sync_jobs FOR EACH ROW EXECUTE FUNCTION public.notify_library_sync_change();
CREATE TRIGGER queue_favorite_change AFTER INSERT OR DELETE ON public.favorites FOR EACH ROW EXECUTE FUNCTION public.capture_library_change();
CREATE TRIGGER queue_private_favorite_change AFTER INSERT OR DELETE ON public.hentai FOR EACH ROW EXECUTE FUNCTION public.capture_library_change();
CREATE TRIGGER refresh_hentai_revision BEFORE UPDATE ON public.hentai FOR EACH ROW EXECUTE FUNCTION public.refresh_hentai_revision();
CREATE TRIGGER manage_list_share_slug BEFORE INSERT OR UPDATE OF visibility, share_slug ON public.lists FOR EACH ROW EXECUTE FUNCTION public.manage_list_share_slug();
CREATE TRIGGER profiles_initialize_privacy AFTER INSERT ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.initialize_profile_privacy();
CREATE TRIGGER queue_progress_change AFTER INSERT OR UPDATE ON public.user_media_progress FOR EACH ROW EXECUTE FUNCTION public.capture_library_change();
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

alter table public.anilist_connections enable row level security;
alter table public.anilist_sync_jobs enable row level security;
alter table public.anilist_sync_worker enable row level security;
alter table public.characters enable row level security;
alter table public.favorites enable row level security;
alter table public.friendships enable row level security;
alter table public.hentai enable row level security;
alter table public.library_sync_pending enable row level security;
alter table public.list_follows enable row level security;
alter table public.list_media enable row level security;
alter table public.lists enable row level security;
alter table public.mal_connections enable row level security;
alter table public.media enable row level security;
alter table public.profile_avatars enable row level security;
alter table public.profile_highlights enable row level security;
alter table public.profile_privacy enable row level security;
alter table public.profiles enable row level security;
alter table public.user_media_progress enable row level security;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('anitrack-profile-images', 'anitrack-profile-images', 't', '245760', '{image/webp}') on conflict (id) do nothing;

create policy "Character identities are readable" on public.characters as PERMISSIVE for SELECT to public using (true);
create policy "Users can delete their own favorites" on public.favorites as PERMISSIVE for DELETE to public using ((auth.uid() = user_id));
create policy "Users can insert their own favorites" on public.favorites as PERMISSIVE for INSERT to public with check ((auth.uid() = user_id));
create policy "Users can view their own favorites" on public.favorites as PERMISSIVE for SELECT to public using ((auth.uid() = user_id));
create policy "Visible library favorites are readable" on public.favorites as PERMISSIVE for SELECT to public using ((EXISTS ( SELECT 1
   FROM public.profile_privacy pp
  WHERE ((pp.user_id = favorites.user_id) AND public.can_view_profile_content(favorites.user_id, pp.library_favorites_visibility)))));
create policy "Participants read their friendships" on public.friendships as PERMISSIVE for SELECT to public using (((auth.uid() = requester_id) OR (auth.uid() = addressee_id)));
create policy "Users can delete their own hentai entries" on public.hentai as PERMISSIVE for DELETE to public using ((auth.uid() = user_id));
create policy "Users can insert their own hentai entries" on public.hentai as PERMISSIVE for INSERT to public with check ((auth.uid() = user_id));
create policy "Users can update their own hentai entries" on public.hentai as PERMISSIVE for UPDATE to public using ((auth.uid() = user_id)) with check ((auth.uid() = user_id));
create policy "Users can view their own hentai entries" on public.hentai as PERMISSIVE for SELECT to public using ((auth.uid() = user_id));
create policy hentai_owner_update on public.hentai as PERMISSIVE for UPDATE to authenticated using ((user_id = auth.uid())) with check ((user_id = auth.uid()));
create policy hentai_owner_update_guard on public.hentai as RESTRICTIVE for UPDATE to authenticated using ((user_id = auth.uid())) with check ((user_id = auth.uid()));
create policy own_pending_read on public.library_sync_pending as PERMISSIVE for SELECT to authenticated using ((user_id = auth.uid()));
create policy list_follows_own_delete on public.list_follows as PERMISSIVE for DELETE to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy list_follows_own_read on public.list_follows as PERMISSIVE for SELECT to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy "Users can delete media from their own lists" on public.list_media as PERMISSIVE for DELETE to authenticated using ((EXISTS ( SELECT 1
   FROM public.lists
  WHERE ((lists.id = list_media.list_id) AND (lists.user_id = auth.uid())))));
create policy "Users can insert media into their own lists" on public.list_media as PERMISSIVE for INSERT to authenticated with check ((EXISTS ( SELECT 1
   FROM public.lists
  WHERE ((lists.id = list_media.list_id) AND (lists.user_id = auth.uid())))));
create policy "Users can update media in their own lists" on public.list_media as PERMISSIVE for UPDATE to authenticated using ((EXISTS ( SELECT 1
   FROM public.lists
  WHERE ((lists.id = list_media.list_id) AND (lists.user_id = auth.uid()))))) with check ((EXISTS ( SELECT 1
   FROM public.lists
  WHERE ((lists.id = list_media.list_id) AND (lists.user_id = auth.uid())))));
create policy "Users can view media in their own lists" on public.list_media as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM public.lists
  WHERE ((lists.id = list_media.list_id) AND (lists.user_id = auth.uid())))));
create policy list_media_owner_delete on public.list_media as PERMISSIVE for DELETE to authenticated using ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid))))));
create policy list_media_owner_delete_guard on public.list_media as RESTRICTIVE for DELETE to anon, authenticated using ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid))))));
create policy list_media_owner_insert on public.list_media as PERMISSIVE for INSERT to authenticated with check ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid))))));
create policy list_media_owner_insert_guard on public.list_media as RESTRICTIVE for INSERT to anon, authenticated with check ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid))))));
create policy list_media_owner_update on public.list_media as PERMISSIVE for UPDATE to authenticated using ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid)))))) with check ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid))))));
create policy list_media_owner_update_guard on public.list_media as RESTRICTIVE for UPDATE to anon, authenticated using ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid)))))) with check ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND (l.user_id = ( SELECT auth.uid() AS uid))))));
create policy list_media_visibility_read on public.list_media as PERMISSIVE for SELECT to anon, authenticated using ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND ((l.user_id = ( SELECT auth.uid() AS uid)) OR (l.visibility = 'public'::text))))));
create policy list_media_visibility_read_guard on public.list_media as RESTRICTIVE for SELECT to anon, authenticated using ((EXISTS ( SELECT 1
   FROM public.lists l
  WHERE ((l.id = list_media.list_id) AND ((l.user_id = ( SELECT auth.uid() AS uid)) OR (l.visibility = 'public'::text))))));
create policy "Users can delete their own lists" on public.lists as PERMISSIVE for DELETE to authenticated using ((auth.uid() = user_id));
create policy "Users can insert their own lists" on public.lists as PERMISSIVE for INSERT to authenticated with check ((auth.uid() = user_id));
create policy "Users can update their own lists" on public.lists as PERMISSIVE for UPDATE to authenticated using ((auth.uid() = user_id)) with check ((auth.uid() = user_id));
create policy "Users can view their own lists" on public.lists as PERMISSIVE for SELECT to authenticated using ((auth.uid() = user_id));
create policy lists_owner_delete on public.lists as PERMISSIVE for DELETE to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy lists_owner_delete_guard on public.lists as RESTRICTIVE for DELETE to anon, authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy lists_owner_insert on public.lists as PERMISSIVE for INSERT to authenticated with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy lists_owner_insert_guard on public.lists as RESTRICTIVE for INSERT to anon, authenticated with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy lists_owner_update on public.lists as PERMISSIVE for UPDATE to authenticated using ((user_id = ( SELECT auth.uid() AS uid))) with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy lists_owner_update_guard on public.lists as RESTRICTIVE for UPDATE to anon, authenticated using ((user_id = ( SELECT auth.uid() AS uid))) with check ((user_id = ( SELECT auth.uid() AS uid)));
create policy lists_visibility_read on public.lists as PERMISSIVE for SELECT to anon, authenticated using (((user_id = ( SELECT auth.uid() AS uid)) OR (visibility = 'public'::text)));
create policy lists_visibility_read_guard on public.lists as RESTRICTIVE for SELECT to anon, authenticated using (((user_id = ( SELECT auth.uid() AS uid)) OR (visibility = 'public'::text)));
create policy "Anyone can view media" on public.media as PERMISSIVE for SELECT to public using (true);
create policy "Authenticated users can insert media" on public.media as PERMISSIVE for INSERT to authenticated with check (true);
create policy "Authenticated users can update media" on public.media as PERMISSIVE for UPDATE to authenticated using (true) with check (true);
create policy "Active profile avatars are visible to users" on public.profile_avatars as PERMISSIVE for SELECT to authenticated using (active);
create policy "Users delete their own profile highlights" on public.profile_highlights as PERMISSIVE for DELETE to public using ((auth.uid() = user_id));
create policy "Users insert their own profile highlights" on public.profile_highlights as PERMISSIVE for INSERT to public with check ((auth.uid() = user_id));
create policy "Users update their own profile highlights" on public.profile_highlights as PERMISSIVE for UPDATE to public using ((auth.uid() = user_id)) with check ((auth.uid() = user_id));
create policy "Visible profile highlights are readable" on public.profile_highlights as PERMISSIVE for SELECT to public using ((EXISTS ( SELECT 1
   FROM public.profile_privacy pp
  WHERE ((pp.user_id = profile_highlights.user_id) AND public.can_view_profile_content(profile_highlights.user_id,
        CASE profile_highlights.category
            WHEN 'anime'::text THEN pp.featured_anime_visibility
            WHEN 'manga'::text THEN pp.featured_manga_visibility
            ELSE pp.featured_characters_visibility
        END)))));
create policy "Users read their privacy settings" on public.profile_privacy as PERMISSIVE for SELECT to public using ((auth.uid() = user_id));
create policy "Public profiles are viewable by everyone." on public.profiles as PERMISSIVE for SELECT to public using (true);
create policy "Users can update own profile." on public.profiles as PERMISSIVE for UPDATE to public using ((auth.uid() = id));
create policy "Users can delete their own progress" on public.user_media_progress as PERMISSIVE for DELETE to authenticated using ((auth.uid() = user_id));
create policy "Users can insert their own progress" on public.user_media_progress as PERMISSIVE for INSERT to authenticated with check ((auth.uid() = user_id));
create policy "Users can update their own progress" on public.user_media_progress as PERMISSIVE for UPDATE to authenticated using ((auth.uid() = user_id)) with check ((auth.uid() = user_id));
create policy "Users can view their own progress" on public.user_media_progress as PERMISSIVE for SELECT to authenticated using ((auth.uid() = user_id));
create policy anitrack_profile_images_server_only on storage.objects as RESTRICTIVE for ALL to anon, authenticated using ((bucket_id <> 'anitrack-profile-images'::text)) with check ((bucket_id <> 'anitrack-profile-images'::text));

revoke all on public.anilist_connections from public, anon, authenticated, service_role;
revoke all on public.anilist_sync_jobs from public, anon, authenticated, service_role;
revoke all on public.anilist_sync_worker from public, anon, authenticated, service_role;
revoke all on public.characters from public, anon, authenticated, service_role;
revoke all on public.favorites from public, anon, authenticated, service_role;
revoke all on public.friendships from public, anon, authenticated, service_role;
revoke all on public.hentai from public, anon, authenticated, service_role;
revoke all on public.library_sync_pending from public, anon, authenticated, service_role;
revoke all on public.list_follows from public, anon, authenticated, service_role;
revoke all on public.list_media from public, anon, authenticated, service_role;
revoke all on public.lists from public, anon, authenticated, service_role;
revoke all on public.mal_connections from public, anon, authenticated, service_role;
revoke all on public.media from public, anon, authenticated, service_role;
revoke all on public.profile_avatars from public, anon, authenticated, service_role;
revoke all on public.profile_highlights from public, anon, authenticated, service_role;
revoke all on public.profile_privacy from public, anon, authenticated, service_role;
revoke all on public.profiles from public, anon, authenticated, service_role;
revoke all on public.user_media_progress from public, anon, authenticated, service_role;

grant delete, insert, maintain, references, select, trigger, truncate, update on public.anilist_connections to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.anilist_sync_jobs to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.anilist_sync_worker to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.characters to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.characters to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.characters to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.favorites to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.favorites to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.favorites to service_role;
grant maintain, references, select, trigger, truncate on public.friendships to anon;
grant maintain, references, select, trigger, truncate on public.friendships to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.friendships to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.hentai to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.hentai to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.hentai to service_role;
grant select on public.library_sync_pending to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.library_sync_pending to service_role;
grant delete on public.list_follows to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.list_follows to service_role;
grant select on public.list_media to anon;
grant delete, insert, select, update on public.list_media to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.list_media to service_role;
grant select on public.lists to anon;
grant delete, select on public.lists to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.lists to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.mal_connections to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.media to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.media to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.media to service_role;
grant select on public.profile_avatars to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profile_avatars to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profile_highlights to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profile_highlights to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profile_highlights to service_role;
grant maintain, references, select, trigger, truncate on public.profile_privacy to anon;
grant maintain, references, select, trigger, truncate on public.profile_privacy to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profile_privacy to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profiles to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profiles to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.profiles to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.user_media_progress to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.user_media_progress to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on public.user_media_progress to service_role;

grant insert (source_anime, is_original, tags) on public.hentai to authenticated;
grant select (watch_link, revision, source_anime, is_original, tags) on public.hentai to authenticated;
grant update (title, image, type, description, watch_link, source_anime, is_original, tags) on public.hentai to authenticated;
grant select (user_id, list_id, created_at) on public.list_follows to authenticated;
grant insert (id, name, description, user_id, created_at, updated_at, visibility, share_slug) on public.lists to authenticated;
grant update (id, name, description, user_id, created_at, updated_at, visibility, share_slug) on public.lists to authenticated;

revoke all on routine public.backup_schema() from public, anon, authenticated, service_role;
grant execute on routine public.backup_schema() to service_role;
revoke all on routine public.can_view_profile_content(uuid,public.visibility_level,uuid) from public, anon, authenticated, service_role;
grant execute on routine public.can_view_profile_content(uuid,public.visibility_level,uuid) to anon, authenticated, service_role;
revoke all on routine public.capture_library_change() from public, anon, authenticated, service_role;
grant execute on routine public.capture_library_change() to anon, authenticated, service_role;
revoke all on routine public.claim_anilist_sync_step(uuid) from public, anon, authenticated, service_role;
grant execute on routine public.claim_anilist_sync_step(uuid) to service_role;
revoke all on routine public.copy_shared_list(text,uuid) from public, anon, authenticated, service_role;
grant execute on routine public.copy_shared_list(text,uuid) to authenticated, service_role;
revoke all on routine public.finish_anilist_sync_step(uuid,uuid,jsonb,text,text,integer,integer) from public, anon, authenticated, service_role;
grant execute on routine public.finish_anilist_sync_step(uuid,uuid,jsonb,text,text,integer,integer) to service_role;
revoke all on routine public.follow_shared_list(text) from public, anon, authenticated, service_role;
grant execute on routine public.follow_shared_list(text) to authenticated, service_role;
revoke all on routine public.get_hentai_filter_options() from public, anon, authenticated, service_role;
grant execute on routine public.get_hentai_filter_options() to authenticated, service_role;
revoke all on routine public.get_hentai_source_animes() from public, anon, authenticated, service_role;
grant execute on routine public.get_hentai_source_animes() to authenticated, service_role;
revoke all on routine public.get_my_favorites_page(jsonb) from public, anon, authenticated, service_role;
grant execute on routine public.get_my_favorites_page(jsonb) to authenticated, service_role;
revoke all on routine public.get_my_followed_lists(integer,integer) from public, anon, authenticated, service_role;
grant execute on routine public.get_my_followed_lists(integer,integer) to authenticated, service_role;
revoke all on routine public.get_my_lists_page(jsonb) from public, anon, authenticated, service_role;
grant execute on routine public.get_my_lists_page(jsonb) to authenticated, service_role;
revoke all on routine public.get_my_social_connections() from public, anon, authenticated, service_role;
grant execute on routine public.get_my_social_connections() to anon, authenticated, service_role;
revoke all on routine public.get_profile_image_versions(uuid[]) from public, anon, authenticated, service_role;
grant execute on routine public.get_profile_image_versions(uuid[]) to anon, authenticated, service_role;
revoke all on routine public.get_shared_list(text,integer,integer) from public, anon, authenticated, service_role;
grant execute on routine public.get_shared_list(text,integer,integer) to anon, authenticated, service_role;
revoke all on routine public.get_social_profile(text) from public, anon, authenticated, service_role;
grant execute on routine public.get_social_profile(text) to anon, authenticated, service_role;
revoke all on routine public.get_visible_profile_anime_summary(uuid,text) from public, anon, authenticated, service_role;
grant execute on routine public.get_visible_profile_anime_summary(uuid,text) to anon, authenticated, service_role;
revoke all on routine public.get_visible_profile_favorites(uuid,integer,integer) from public, anon, authenticated, service_role;
grant execute on routine public.get_visible_profile_favorites(uuid,integer,integer) to anon, authenticated, service_role;
revoke all on routine public.get_visible_profile_highlights(uuid) from public, anon, authenticated, service_role;
grant execute on routine public.get_visible_profile_highlights(uuid) to anon, authenticated, service_role;
revoke all on routine public.handle_new_user() from public, anon, authenticated, service_role;
grant execute on routine public.handle_new_user() to public, anon, authenticated, service_role;
revoke all on routine public.initialize_profile_privacy() from public, anon, authenticated, service_role;
grant execute on routine public.initialize_profile_privacy() to public, anon, authenticated, service_role;
revoke all on routine public.is_friend(uuid,uuid) from public, anon, authenticated, service_role;
grant execute on routine public.is_friend(uuid,uuid) to anon, authenticated, service_role;
revoke all on routine public.library_sync_next_delay() from public, anon, authenticated, service_role;
grant execute on routine public.library_sync_next_delay() to service_role;
revoke all on routine public.manage_list_share_slug() from public, anon, authenticated, service_role;
grant execute on routine public.manage_list_share_slug() to service_role;
revoke all on routine public.normalize_favorite_search(text) from public, anon, authenticated, service_role;
grant execute on routine public.normalize_favorite_search(text) to authenticated, service_role;
revoke all on routine public.notify_library_sync_change() from public, anon, authenticated, service_role;
grant execute on routine public.notify_library_sync_change() to service_role;
revoke all on routine public.refresh_hentai_revision() from public, anon, authenticated, service_role;
grant execute on routine public.refresh_hentai_revision() to anon, authenticated, service_role;
revoke all on routine public.remove_friendship(uuid) from public, anon, authenticated, service_role;
grant execute on routine public.remove_friendship(uuid) to anon, authenticated, service_role;
revoke all on routine public.respond_friend_request(uuid,boolean) from public, anon, authenticated, service_role;
grant execute on routine public.respond_friend_request(uuid,boolean) to anon, authenticated, service_role;
revoke all on routine public.save_profile_highlights(jsonb) from public, anon, authenticated, service_role;
grant execute on routine public.save_profile_highlights(jsonb) to anon, authenticated, service_role;
revoke all on routine public.save_profile_highlights_v3(jsonb) from public, anon, authenticated, service_role;
grant execute on routine public.save_profile_highlights_v3(jsonb) to anon, authenticated, service_role;
revoke all on routine public.search_profiles(text,integer) from public, anon, authenticated, service_role;
grant execute on routine public.search_profiles(text,integer) to anon, authenticated, service_role;
revoke all on routine public.send_friend_request(uuid) from public, anon, authenticated, service_role;
grant execute on routine public.send_friend_request(uuid) to anon, authenticated, service_role;
revoke all on routine public.set_my_profile_avatar(uuid) from public, anon, authenticated, service_role;
grant execute on routine public.set_my_profile_avatar(uuid) to authenticated, service_role;
revoke all on routine public.update_profile_privacy(public.visibility_level,public.visibility_level,public.visibility_level,public.visibility_level) from public, anon, authenticated, service_role;
grant execute on routine public.update_profile_privacy(public.visibility_level,public.visibility_level,public.visibility_level,public.visibility_level) to anon, authenticated, service_role;
revoke all on routine public.update_social_profile(text,text,boolean,boolean) from public, anon, authenticated, service_role;
grant execute on routine public.update_social_profile(text,text,boolean,boolean) to anon, authenticated, service_role;

notify pgrst, 'reload schema';

commit;
