// Copias de seguridad de AniTrack: una por día en una carpeta que sincroniza Google Drive.
// Sin dependencias, para que la tarea programada funcione aunque node_modules falte o esté roto.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { isDeepStrictEqual } from 'node:util';
import { gunzipSync, gzipSync } from 'node:zlib';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const FORMAT = 'anitrack-respaldo';
const KEPT_DAYS = 14;
const NAME = /^AniTrack (\d{4}-\d{2}-\d{2}) \d{2}\.\d{2}\.\d{2}\.json\.gz$/;
// Estado de trabajos en curso: no son datos de nadie y restaurarlos los volvería a ejecutar.
const TRANSIENT = new Set(['anilist_sync_jobs', 'anilist_sync_worker']);
const LIBRARY = ['media', 'favorites', 'user_media_progress', 'hentai'];

export class BackupError extends Error {}

// ---------- Supabase ----------

export function readEnv(root = ROOT) {
  const env = {};
  for (const file of ['.env', '.env.local']) {
    if (!existsSync(join(root, file))) continue;
    for (const line of readFileSync(join(root, file), 'utf8').split(/\r?\n/)) {
      const match = line.match(/^\s*([A-Z][A-Z0-9_]*)=(.*)$/);
      if (match) env[match[1]] = match[2].trim().replace(/^(["'])(.*)\1$/, '$2');
    }
  }
  return env;
}

export function connect({ url, key, fetcher = fetch }) {
  if (!url || !key) throw new BackupError('Faltan NEXT_PUBLIC_SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY en .env.');
  const auth = { apikey: key, ...(key.startsWith('sb_') ? {} : { Authorization: `Bearer ${key}` }) };
  async function call(path, { body, headers, ...init } = {}) {
    const raw = body instanceof Uint8Array;
    let response;
    try {
      response = await fetcher(url.replace(/\/$/, '') + path, {
        ...init, body: body === undefined || raw ? body : JSON.stringify(body),
        headers: { ...auth, ...(body !== undefined && !raw ? { 'Content-Type': 'application/json' } : {}), ...headers },
        signal: AbortSignal.timeout(60_000),
      });
    } catch { throw new BackupError('No se pudo conectar con Supabase.'); }
    if (response.ok) return response;
    const detail = await response.json().catch(() => ({}));
    throw Object.assign(new BackupError(`Supabase respondió ${response.status}: ${detail.message ?? detail.msg ?? 'sin detalle'}`), { status: response.status, code: detail.code });
  }
  return { host: new URL(url).host, call };
}

/** Tablas publicadas, con su clave y sus relaciones. Una tabla nueva se copia sin nombrarla acá. */
export async function describeTables(db) {
  const spec = await (await db.call('/rest/v1/')).json();
  const tables = {};
  for (const [name, definition] of Object.entries(spec.definitions ?? {})) {
    if (!spec.paths?.[`/${name}`]?.post) continue; // Las vistas de solo lectura no se restauran.
    const columns = Object.entries(definition.properties ?? {});
    tables[name] = {
      columns: columns.map(([column]) => column),
      key: columns.filter(([, value]) => value.description?.includes('<pk/>')).map(([column]) => column),
      links: columns.flatMap(([column, value]) => {
        const link = value.description?.match(/<fk table='([^']+)' column='([^']+)'\/>/);
        return link ? [{ column, table: link[1], target: link[2] }] : [];
      }),
    };
  }
  if (!Object.keys(tables).length) throw new BackupError('Supabase no devolvió ninguna tabla. Revisá la clave de servicio.');
  return tables;
}

async function readTable(db, name, key) {
  if (!key.length) throw new BackupError(`La tabla ${name} no tiene clave primaria.`);
  const rows = [];
  for (;;) {
    const response = await db.call(`/rest/v1/${name}?select=*&order=${key.join(',')}&limit=1000&offset=${rows.length}`, { headers: { Prefer: 'count=exact' } });
    const page = await response.json();
    const total = Number(response.headers.get('content-range')?.split('/')[1]);
    if (!Array.isArray(page) || !Number.isSafeInteger(total)) throw new BackupError(`Respuesta inesperada al leer ${name}.`);
    rows.push(...page);
    if (rows.length === total) break;
    if (!page.length || rows.length > total) throw new BackupError(`La tabla ${name} cambió mientras se leía.`);
  }
  if (new Set(rows.map(row => keyOf(row, key))).size !== rows.length) throw new BackupError(`La tabla ${name} cambió mientras se leía.`);
  return rows;
}

const keyOf = (row, key) => JSON.stringify(key.map(column => row[column]));

async function readUsers(db) {
  const users = [];
  for (let page = 1; ; page++) {
    const batch = (await (await db.call(`/auth/v1/admin/users?page=${page}&per_page=200`)).json()).users;
    if (!Array.isArray(batch)) throw new BackupError('Supabase no devolvió las cuentas.');
    users.push(...batch.map(user => ({ id: user.id, email: user.email ?? null, confirmed: Boolean(user.email_confirmed_at), metadata: user.user_metadata ?? {} })));
    if (batch.length < 200) return users;
  }
}

async function readFiles(db) {
  const files = [];
  const walk = async (bucket, prefix) => {
    for (let offset = 0; ; offset += 100) {
      const page = await (await db.call(`/storage/v1/object/list/${encodeURIComponent(bucket)}`, { method: 'POST', body: { prefix, limit: 100, offset, sortBy: { column: 'name', order: 'asc' } } })).json();
      for (const entry of page) {
        const path = prefix + entry.name;
        if (entry.id === null) { await walk(bucket, `${path}/`); continue; }
        const response = await db.call(`/storage/v1/object/${encodeURIComponent(bucket)}/${path.split('/').map(encodeURIComponent).join('/')}`);
        files.push({ bucket, path, type: entry.metadata?.mimetype ?? 'application/octet-stream', data: Buffer.from(await response.arrayBuffer()).toString('base64') });
      }
      if (page.length < 100) return;
    }
  };
  for (const bucket of await (await db.call('/storage/v1/bucket')).json()) await walk(bucket.id, '');
  return files;
}

// ---------- Copiar ----------

/** Filas que apuntan a otra que no está en la copia. */
export function brokenLinks(tables, data) {
  const problems = [];
  for (const [name, { links }] of Object.entries(tables)) {
    for (const { column, table, target } of links) {
      if (!data[name] || !data[table]) continue;
      const known = new Set(data[table].map(row => row[target]));
      const lost = data[name].filter(row => row[column] !== null && !known.has(row[column])).length;
      if (lost) problems.push(`${name}.${column}: ${lost}`);
    }
  }
  return problems;
}

export async function takeSnapshot(db) {
  const all = await describeTables(db);
  // Los accesos a AniList y MAL no salen de Supabase: después de restaurar se vuelven a conectar.
  const tables = Object.fromEntries(Object.entries(all).filter(([name, table]) => !TRANSIENT.has(name) && !table.columns.some(column => column.endsWith('_encrypted'))));
  let data, failure;
  // Si alguien guarda algo mientras se lee, las tablas pueden no coincidir entre sí: se lee de nuevo.
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      data = {};
      for (const [name, table] of Object.entries(tables)) data[name] = await readTable(db, name, table.key);
      const broken = brokenLinks(tables, data);
      if (!broken.length) { failure = null; break; }
      failure = new BackupError(`La copia quedó incompleta (${broken.join('; ')}).`);
    } catch (error) {
      if (error.status) throw error;
      failure = error;
    }
  }
  if (failure) throw failure;
  if (!LIBRARY.some(name => data[name]?.length)) throw new BackupError('La biblioteca está vacía: no se guarda una copia sin datos.');
  let schema = null;
  try { schema = await (await db.call('/rest/v1/rpc/backup_schema', { method: 'POST', body: {} })).json(); }
  catch (error) { if (error.status !== 404) throw error; }
  return { format: FORMAT, version: 1, createdAt: new Date().toISOString(), project: db.host, schema, tables, data, users: await readUsers(db), files: await readFiles(db) };
}

const pad = value => String(value).padStart(2, '0');
const dayOf = date => `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
const fileName = date => `AniTrack ${dayOf(date)} ${pad(date.getHours())}.${pad(date.getMinutes())}.${pad(date.getSeconds())}.json.gz`;

/** De la más nueva a la más vieja. */
export const copiesIn = folder => existsSync(folder) ? readdirSync(folder).filter(name => NAME.test(name)).sort().reverse() : [];

/** Quedan los últimos 14 días con copia y, además, la primera copia de cada mes. */
export function expired(names) {
  const sorted = [...names].sort().reverse();
  const recent = new Set([...new Set(sorted.map(name => name.match(NAME)[1]))].slice(0, KEPT_DAYS));
  const monthly = new Map(sorted.map(name => [name.match(NAME)[1].slice(0, 7), name]));
  return sorted.filter(name => !recent.has(name.match(NAME)[1]) && monthly.get(name.match(NAME)[1].slice(0, 7)) !== name);
}

export function saveSnapshot(snapshot, folder, now = new Date()) {
  // Si falta la carpeta de arriba, Drive está cerrado: crearla dejaría copias que nadie sincroniza.
  if (!existsSync(dirname(folder))) throw new BackupError(`No está ${dirname(folder)}. ¿Google Drive está abierto?`);
  mkdirSync(folder, { recursive: true });
  const name = fileName(now);
  if (existsSync(join(folder, name))) throw new BackupError('Ya hay una copia de este mismo segundo.');
  const bytes = gzipSync(JSON.stringify(snapshot));
  const local = join(tmpdir(), `anitrack-${process.pid}.tmp`);
  const partial = join(folder, 'copia.parcial');
  try {
    writeFileSync(local, bytes);
    copyFileSync(local, partial);
    const hash = value => createHash('sha256').update(value).digest('hex');
    if (hash(readFileSync(partial)) !== hash(bytes)) throw new BackupError('Lo escrito no coincide con el original.');
    renameSync(partial, join(folder, name));
  } finally { rmSync(local, { force: true }); }
  // La copia nueva ya está. Si una vieja no se puede borrar, se intenta con la próxima.
  try { for (const old of expired(copiesIn(folder))) rmSync(join(folder, old)); } catch { /* se reintenta mañana */ }
  return join(folder, name);
}

export function openSnapshot(path) {
  let snapshot;
  try { snapshot = JSON.parse(gunzipSync(readFileSync(path)).toString('utf8')); }
  catch { throw new BackupError(`No se pudo leer la copia ${path}.`); }
  if (snapshot.format !== FORMAT || snapshot.version !== 1 || !snapshot.data || !snapshot.tables) throw new BackupError('El archivo no es una copia de AniTrack.');
  const broken = brokenLinks(snapshot.tables, snapshot.data);
  if (broken.length) throw new BackupError(`La copia está incompleta (${broken.join('; ')}).`);
  return snapshot;
}

// ---------- Restaurar ----------

/** Primero las tablas a las que otras apuntan. */
export function restoreOrder(tables) {
  const order = [];
  const visit = (name, path) => {
    if (!tables[name] || order.includes(name) || path.includes(name)) return;
    for (const link of tables[name].links) visit(link.table, [...path, name]);
    order.push(name);
  };
  for (const name of Object.keys(tables).sort()) visit(name, []);
  return order;
}

/** Dentro de una tabla que se apunta a sí misma, primero las filas de origen. */
function parentsFirst(rows, links, name) {
  const own = links.filter(link => link.table === name);
  if (!own.length) return rows;
  const pending = new Map(rows.map(row => [row[own[0].target], row]));
  const sorted = [];
  const visit = row => {
    if (!pending.delete(row[own[0].target])) return;
    for (const { column } of own) if (pending.has(row[column])) visit(pending.get(row[column]));
    sorted.push(row);
  };
  for (const row of rows) visit(row);
  return sorted;
}

/**
 * Compara la copia con la base. Sin `apply` no escribe nada.
 * Nunca borra: agrega lo que falta y, con `overwrite`, vuelve al valor de la copia lo que cambió.
 * En una base sin biblioteca siempre pisa, porque los perfiles recién creados vienen vacíos.
 */
export async function restoreSnapshot(db, snapshot, { apply = false, overwrite = false, beforeWrite = async () => {} } = {}) {
  const live = await describeTables(db);
  const names = restoreOrder(snapshot.tables).filter(name => snapshot.data[name]?.length);
  const absent = names.filter(name => !live[name]);
  if (absent.length) throw new BackupError(`Faltan tablas en este proyecto (${absent.join(', ')}). Ejecutá primero el esquema de la copia.`);
  const current = {};
  for (const name of names) current[name] = await readTable(db, name, live[name].key);
  const empty = LIBRARY.every(name => !current[name]?.length);
  const replace = overwrite || empty;
  const result = { empty, users: 0, files: 0, tables: {}, problems: [] };

  // IDs de la copia que en esta base son otros: cuentas creadas de nuevo o títulos vueltos a agregar.
  const ids = new Map();
  const accounts = await readUsers(db);
  const missingUsers = [];
  for (const user of snapshot.users) {
    if (accounts.some(account => account.id === user.id)) continue;
    const same = user.email && accounts.find(account => account.email?.toLowerCase() === user.email.toLowerCase());
    if (same) ids.set(user.id, same.id); else missingUsers.push(user);
  }
  result.users = missingUsers.length;
  const title = row => `${row.type}:${row.mal_id}`;
  const liveMedia = new Set((current.media ?? []).map(row => row.id));
  const liveTitles = new Map((current.media ?? []).map(row => [title(row), row.id]));
  for (const row of snapshot.data.media ?? []) {
    if (!liveMedia.has(row.id) && liveTitles.has(title(row))) ids.set(row.id, liveTitles.get(title(row)));
  }
  const translate = row => Object.fromEntries(Object.entries(row).map(([column, value]) => [column, ids.get(value) ?? value]));

  const files = snapshot.files.map(file => ({ ...file, path: file.path.split('/').map(part => ids.get(part) ?? part).join('/') }));
  const liveFiles = new Set(empty ? [] : (await readFiles(db)).map(file => `${file.bucket}/${file.path}`));
  const missingFiles = files.filter(file => replace || !liveFiles.has(`${file.bucket}/${file.path}`));
  result.files = missingFiles.length;

  const plan = names.map(name => {
    // Un envío pendiente viejo podría pisar en AniList o MAL un avance más nuevo.
    if (name === 'library_sync_pending' && !empty) return { name, rows: [], counts: { faltan: 0, distintas: 0 } };
    const { key, columns } = live[name];
    const lost = snapshot.tables[name].columns.filter(column => !columns.includes(column));
    if (lost.length) result.problems.push(`${name}: este proyecto no tiene ${lost.join(', ')}.`);
    const known = new Map(current[name].map(row => [keyOf(row, key), row]));
    const rows = snapshot.data[name].map(row => Object.fromEntries(Object.entries(translate(row)).filter(([column]) => columns.includes(column))));
    const missing = rows.filter(row => !known.has(keyOf(row, key)));
    const changed = rows.filter(row => {
      const now = known.get(keyOf(row, key));
      return now && Object.keys(row).some(column => !isDeepStrictEqual(row[column], now[column]));
    });
    return { name, rows: parentsFirst(replace ? [...missing, ...changed] : missing, live[name].links, name), counts: { faltan: missing.length, distintas: changed.length } };
  });
  for (const { name, counts } of plan) result.tables[name] = { ...counts, guardadas: 0 };
  if (!apply) return result;

  await beforeWrite(result);
  for (const user of missingUsers) {
    // La contraseña no está en la copia: se entra con Google o con «Olvidé mi contraseña».
    const created = await (await db.call('/auth/v1/admin/users', { method: 'POST', body: { id: user.id, email: user.email, email_confirm: user.confirmed, user_metadata: user.metadata } })).json();
    if (created.id !== user.id) ids.set(user.id, created.id);
  }
  const write = (name, rows) => db.call(`/rest/v1/${name}?on_conflict=${live[name].key.join(',')}`, {
    method: 'POST', body: rows, headers: { Prefer: `return=minimal,resolution=${replace ? 'merge' : 'ignore'}-duplicates` },
  });
  for (const { name, rows: planned } of plan) {
    let rows = planned.map(translate);
    if (name === 'list_follows' && rows.length) {
      // La base genera un enlace nuevo al crear la lista, y quien la seguía tiene que apuntar a ese.
      const slugs = new Map((await readTable(db, 'lists', live.lists.key)).map(list => [list.id, list.share_slug]));
      rows = rows.map(row => ({ ...row, share_slug: slugs.get(row.list_id) ?? row.share_slug }));
    }
    for (let start = 0; start < rows.length; start += 200) {
      const batch = rows.slice(start, start + 200);
      try { await write(name, batch); result.tables[name].guardadas += batch.length; }
      catch (error) {
        if (!error.code) throw error;
        // Una fila que choca no puede dejar afuera a las otras 199.
        for (const row of batch) {
          try { await write(name, [row]); result.tables[name].guardadas++; }
          catch (failure) { if (!failure.code) throw failure; result.problems.push(`${name} ${keyOf(row, live[name].key)}: ${failure.message}`); }
        }
      }
    }
  }
  for (const file of missingFiles) {
    const path = file.path.split('/').map(part => encodeURIComponent(ids.get(part) ?? part)).join('/');
    await db.call(`/storage/v1/object/${encodeURIComponent(file.bucket)}/${path}`, { method: 'POST', body: new Uint8Array(Buffer.from(file.data, 'base64')), headers: { 'Content-Type': file.type, 'x-upsert': 'true' } });
  }
  return result;
}

// ---------- Uso ----------

const HELP = `Copias de seguridad de AniTrack

  node scripts/respaldo.mjs copiar --carpeta="G:\\Mi unidad\\Anime\\Copias de AniTrack" [--diaria]
  node scripts/respaldo.mjs revisar "<archivo.json.gz>"
  node scripts/respaldo.mjs esquema ["<archivo.json.gz>"]
  node scripts/respaldo.mjs restaurar "<archivo.json.gz>" [--aplicar] [--pisar]

copiar     Guarda una copia. Con --diaria no hace nada si ya hay una de hoy.
revisar    Comprueba una copia y muestra cuánto tiene. No usa la red.
esquema    Escribe supabase/esquema.sql con la estructura actual, o con la de una copia.
restaurar  Muestra qué cambiaría. Con --aplicar agrega lo que falta; con --pisar, además,
           vuelve al valor de la copia lo que cambió después. Nunca borra.`;

/** Aviso de Windows, una vez por día, si hace más de tres días que no hay una copia buena. */
function warnIfStale(folder, message) {
  const last = copiesIn(folder)[0]?.match(NAME)[1];
  if (last && Date.now() - Date.parse(`${last}T00:00:00`) < 4 * 86_400_000) return;
  const marker = join(tmpdir(), 'anitrack-aviso-respaldo.txt');
  const today = dayOf(new Date());
  if (existsSync(marker) && readFileSync(marker, 'utf8') === today) return;
  writeFileSync(marker, today);
  const script = `Add-Type -AssemblyName System.Windows.Forms,System.Drawing; $n = New-Object System.Windows.Forms.NotifyIcon; $n.Icon = [System.Drawing.SystemIcons]::Warning; $n.Visible = $true; $n.ShowBalloonTip(15000, 'AniTrack sin copia de seguridad', $env:ANITRACK_AVISO, 'Warning'); Start-Sleep 15; $n.Dispose()`;
  spawnSync('powershell.exe', ['-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden', '-Command', script], { windowsHide: true, env: { ...process.env, ANITRACK_AVISO: message.slice(0, 200) } });
}

function describe(snapshot) {
  console.log(`Copia del ${new Date(snapshot.createdAt).toLocaleString('es-AR')} · ${snapshot.project}`);
  for (const [name, rows] of Object.entries(snapshot.data)) if (rows.length) console.log(`  ${name}: ${rows.length}`);
  console.log(`  cuentas: ${snapshot.users.length}\n  imágenes: ${snapshot.files.length}\n  esquema: ${snapshot.schema ? 'incluido' : 'NO incluido (falta aplicar 202612270001_backup_schema.sql)'}`);
}

async function main([command, ...rest]) {
  const options = new Map(rest.filter(arg => arg.startsWith('--')).map(arg => { const [name, ...value] = arg.slice(2).split('='); return [name, value.join('=')]; }));
  const path = rest.find(arg => !arg.startsWith('--'));
  const allowed = { copiar: ['carpeta', 'diaria'], revisar: [], esquema: [], restaurar: ['aplicar', 'pisar'] }[command];
  if (!allowed) { console.log(HELP); return; }
  for (const name of options.keys()) if (!allowed.includes(name)) throw new BackupError(`Opción inválida: --${name}`);
  const online = () => { const env = readEnv(); return connect({ url: env.NEXT_PUBLIC_SUPABASE_URL, key: env.SUPABASE_SERVICE_ROLE_KEY }); };

  if (command === 'copiar') {
    const folder = options.get('carpeta') && resolve(options.get('carpeta'));
    if (!folder) throw new BackupError('Indicá --carpeta.');
    if (options.has('diaria') && copiesIn(folder)[0]?.match(NAME)[1] === dayOf(new Date())) return;
    try {
      const saved = saveSnapshot(await takeSnapshot(online()), folder);
      describe(openSnapshot(saved));
      console.log(`Guardada en ${saved}`);
    } catch (error) { if (options.has('diaria')) warnIfStale(folder, error.message); throw error; }
    return;
  }
  if (command === 'esquema') {
    const schema = path ? openSnapshot(path).schema : await (await online().call('/rest/v1/rpc/backup_schema', { method: 'POST', body: {} })).json();
    if (!schema) throw new BackupError('Esa copia no incluye el esquema.');
    writeFileSync(join(ROOT, 'supabase', 'esquema.sql'), schema);
    console.log('Escrito supabase/esquema.sql');
    return;
  }
  if (!path) throw new BackupError('Indicá el archivo de la copia.');
  const snapshot = openSnapshot(path);
  describe(snapshot);
  if (command === 'revisar') return;
  const db = online();
  const apply = options.has('aplicar');
  console.log(`\nDestino: ${db.host}`);
  const result = await restoreSnapshot(db, snapshot, {
    apply, overwrite: options.has('pisar'),
    beforeWrite: async ({ empty }) => { if (!empty) console.log(`Cómo está ahora: ${saveSnapshot(await takeSnapshot(db), dirname(resolve(path)))}`); },
  });
  for (const [name, counts] of Object.entries(result.tables)) if (counts.faltan || counts.distintas) console.log(`  ${name}: faltan ${counts.faltan}, distintas ${counts.distintas}${apply ? `, guardadas ${counts.guardadas}` : ''}`);
  console.log(`  cuentas que faltan: ${result.users}\n  imágenes para subir: ${result.files}`);
  for (const problem of result.problems) console.log(`  ! ${problem}`);
  console.log(apply ? 'Listo.' : 'Vista previa: no se cambió nada. Agregá --aplicar para restaurar.');
  if (result.problems.length) process.exitCode = 1;
}

if (process.argv[1] && pathToFileURL(resolve(process.argv[1])).href === import.meta.url) {
  main(process.argv.slice(2)).catch(error => { console.error(error instanceof BackupError ? error.message : error); process.exitCode = 1; });
}
