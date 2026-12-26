"use client";

import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { createBrowserSyncRunner, type SyncBatch } from "@/lib/browser-sync";
import Dropdown from "@/components/dropdown/dropdown";
import type { PublicAniListSyncJob as SyncJob, SyncProvider } from "@/interfaces/anilist-sync";

const names = { anilist: "AniList", myanimelist: "MyAnimeList" };
const active = (job: SyncJob) => job.status === "running" || job.status === "queued";
interface SyncContextValue { jobs: SyncJob[]; open: (provider: SyncProvider) => void }
const SyncContext = createContext<SyncContextValue | null>(null);

export function LibrarySyncProvider({ children }: { children: ReactNode }) {
  const router = useRouter();
  const [jobs, setJobs] = useState<SyncJob[]>([]);
  const [isOpen, setOpen] = useState(false);
  const [provider, setProvider] = useState<SyncProvider>("anilist");
  const [selection, setSelection] = useState({ anime: true, manga: true });
  const [mode, setMode] = useState<"pending" | "full">("pending");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [connectionLost, setConnectionLost] = useState(false);
  const dialog = useRef<HTMLDialogElement>(null);
  const previous = useRef<SyncJob[]>([]);
  const sessionVersion = useRef({ value: 0 });
  const refresh = useRef<() => void>(() => {});

  const accept = useCallback((next: SyncJob[]) => {
    if (next.some((job) => !active(job) && previous.current.some((old) => old.id === job.id && active(old)))) router.refresh();
    previous.current = next;
    setJobs(next);
  }, [router]);

  useEffect(() => {
    const supabase = createClient();
    const sessionEpoch = sessionVersion.current;
    let disposed = false;
    let userId: string | undefined;
    let runner: ReturnType<typeof createBrowserSyncRunner> | undefined;
    const canRun = () => document.visibilityState === "visible" && navigator.onLine;
    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
      if (disposed || userId === session?.user.id) return;
      userId = session?.user.id;
      sessionEpoch.value++;
      runner?.dispose();
      runner = undefined;
      previous.current = [];
      setJobs([]);
      setConnectionLost(false);
      setOpen(false);
      setError("");
      if (!userId) return;
      runner = createBrowserSyncRunner({
        canRun,
        onJobs: accept,
        onError: setConnectionLost,
        async request(step) {
          const response = await fetch(step ? "/api/library/sync/step" : "/api/library/sync", {
            method: step ? "POST" : "GET", cache: "no-store", signal: AbortSignal.timeout(65_000),
          });
          if (!response.ok) throw Object.assign(new Error("No se pudo actualizar la sincronización."), { status: response.status });
          return await response.json() as SyncBatch;
        },
      });
      const current = runner;
      // Never await Supabase/network work inside its auth callback.
      queueMicrotask(() => current.refresh());
    });
    refresh.current = () => runner?.refresh();
    // Returning to the tab fires visibilitychange and focus together: refresh once.
    let reconcileTimer: ReturnType<typeof setTimeout> | undefined;
    const reconcile = () => {
      clearTimeout(reconcileTimer);
      if (canRun()) reconcileTimer = setTimeout(() => { if (canRun()) runner?.refresh(); }, 150);
      else runner?.pause();
    };
    document.addEventListener("visibilitychange", reconcile);
    window.addEventListener("online", reconcile);
    window.addEventListener("offline", reconcile);
    window.addEventListener("focus", reconcile);
    return () => {
      disposed = true;
      clearTimeout(reconcileTimer);
      sessionEpoch.value++;
      refresh.current = () => {};
      runner?.dispose();
      subscription.unsubscribe();
      document.removeEventListener("visibilitychange", reconcile);
      window.removeEventListener("online", reconcile);
      window.removeEventListener("offline", reconcile);
      window.removeEventListener("focus", reconcile);
    };
  }, [accept]);

  useEffect(() => {
    if (isOpen) {
      dialog.current?.showModal();
      if (dialog.current) dialog.current.scrollTop = 0;
      const overflow = document.body.style.overflow;
      document.body.style.overflow = "hidden";
      return () => { document.body.style.overflow = overflow; };
    }
    dialog.current?.close();
  }, [isOpen]);

  function open(selected: SyncProvider) {
    setProvider(selected); setError(""); setOpen(true); refresh.current();
  }
  function minimize() { setOpen(false); }

  async function mutate(url: string, body?: unknown) {
    const currentSession = sessionVersion.current.value;
    setBusy(true); setError("");
    try {
      const response = await fetch(url, { method: "POST", headers: { "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
      const data = await response.json();
      if (!response.ok) throw new Error(data.error || "No se pudo procesar la solicitud.");
      if (currentSession !== sessionVersion.current.value) return;
      accept([data.job, ...previous.current.filter((job) => job.provider !== data.job.provider)]);
    } catch (failure) { if (currentSession === sessionVersion.current.value) setError(failure instanceof Error ? failure.message : "No se pudo procesar la solicitud."); }
    finally { setBusy(false); if (currentSession === sessionVersion.current.value) refresh.current(); }
  }

  function download(job: SyncJob) {
    const report = [`Sincronización AniTrack ↔ ${names[job.provider]}`, job.message,
      `Importadas: ${job.imported} | Exportadas: ${job.exported} | Actualizadas: ${job.updated} | Omitidas: ${job.skipped}`,
      `Sin cambios: ${job.unchanged ?? 0}`,
      "", "Avisos (hasta 100):", ...job.warnings].join("\n");
    const url = URL.createObjectURL(new Blob([report], { type: "text/plain;charset=utf-8" }));
    const anchor = document.createElement("a"); anchor.href = url; anchor.download = `sync-${job.provider}-${job.id}.txt`; anchor.click();
    window.setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  const renderJob = (job: SyncJob) => (
    <section key={job.id} className="rounded-2xl border border-border p-4" aria-label={`Progreso de ${names[job.provider]}`}>
          <div className="flex flex-wrap items-center justify-between gap-2"><h3 className="font-bold">{names[job.provider]}</h3><span className={`rounded-full px-3 py-1 text-xs font-semibold ${active(job) ? "bg-sky-500/10 text-sky-400" : job.status === "error" ? "bg-red-500/10 text-red-400" : "bg-muted text-muted-foreground"}`}>{job.cancelRequested && active(job) ? "Cancelando…" : { queued: "En cola", running: "En curso", complete: "Completada", error: "Requiere atención", cancelled: "Cancelada" }[job.status]}</span></div>
          <p role="status" className="mt-3 text-sm text-muted-foreground">{job.cancelRequested && active(job) ? "Se detendrá al finalizar la operación en curso. Lo ya sincronizado se conserva." : job.message}</p>
          {active(job) && <progress className="mt-4 h-2 w-full overflow-hidden rounded-full accent-primary [&::-moz-progress-bar]:bg-primary [&::-webkit-progress-bar]:bg-muted [&::-webkit-progress-value]:bg-primary" aria-label={`Avance de ${names[job.provider]}`} max={job.total || undefined} value={job.total ? job.current : undefined} />}
          {active(job) && job.total > 0 && <p className="mt-1 text-right text-xs text-muted-foreground">{job.current} de {job.total} en esta etapa</p>}
          <div className="mt-4 grid grid-cols-2 gap-2 sm:grid-cols-4">{[["Importadas", job.imported], ["Exportadas", job.exported], ["Actualizadas", job.updated], ["Omitidas", job.skipped]].map(([label, count]) => <div key={label} className="rounded-xl bg-muted/60 p-3 text-center"><strong className="block text-lg">{count}</strong><span className="text-xs text-muted-foreground">{label}</span></div>)}</div>
          {(job.unchanged ?? 0) > 0 && <p className="mt-3 text-xs text-muted-foreground">{job.unchanged} series ya coinciden y no necesitan cambios.</p>}
          {active(job) && job.attempts > 0 && <p className="mt-3 text-xs text-amber-500">Reintento {job.attempts} de 8 · próximo intento: {new Date(job.nextRunAt).toLocaleTimeString("es-AR")}</p>}
          <p className="mt-3 text-xs text-muted-foreground">{active(job) ? "Último avance: " : "Actualizado: "}<time dateTime={job.updatedAt}>{new Date(job.updatedAt).toLocaleString("es-AR", { dateStyle: "short", timeStyle: "short" })}</time></p>
          {job.warnings.length > 0 && <details className="mt-3 text-sm text-muted-foreground"><summary className="cursor-pointer">Ver avisos y series omitidas</summary><ul className="mt-2 max-h-40 space-y-1 overflow-auto text-xs">{job.warnings.map((warning, index) => <li key={index}>{warning}</li>)}</ul></details>}
          <div className="mt-4 flex flex-wrap justify-end gap-3">
            <button type="button" onClick={() => download(job)} className="cursor-pointer rounded-xl border border-border px-3 py-2 text-xs font-semibold transition hover:bg-muted">Descargar informe</button>
            {active(job) && <button type="button" disabled={busy || job.cancelRequested} onClick={() => void mutate(`/api/library/sync/${job.id}/cancel`)} className="cursor-pointer rounded-xl border border-red-500/30 bg-red-500/10 px-3 py-2 text-xs font-semibold text-red-400 transition hover:bg-red-500/20 disabled:cursor-wait disabled:opacity-50">{job.cancelRequested ? "Cancelando…" : "Cancelar sincronización"}</button>}
          </div>
    </section>
  );

  const runningJobs = jobs.filter(active);
  const finishedJobs = jobs.filter((job) => !active(job)).sort((a, b) => Date.parse(b.updatedAt) - Date.parse(a.updatedAt));
  const running = runningJobs.length > 0;
  const selectedJob = jobs.find((job) => job.provider === provider);
  return <SyncContext.Provider value={{ jobs, open }}>
    {children}
    {running && !isOpen && <button type="button" onClick={() => open(jobs.find(active)!.provider)} aria-label="Abrir progreso de sincronización en curso" aria-haspopup="dialog" className="fixed bottom-5 right-5 z-[200] flex cursor-pointer items-center gap-2 rounded-full border border-primary/30 bg-card p-4 text-primary shadow-xl transition hover:bg-primary/10 focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary">
      <span className="material-symbols-outlined animate-spin">sync</span>
      <span className="hidden text-sm font-bold sm:inline">Sincronizaciones</span>
      <span aria-label="En curso" className="absolute right-0 top-0 size-3 animate-pulse rounded-full border-2 border-background bg-sky-400" />
    </button>}
    <dialog ref={dialog} onCancel={(event) => { event.preventDefault(); minimize(); }} onClose={minimize} onClick={(event) => { if (event.target === event.currentTarget) minimize(); }} aria-labelledby="library-sync-title" className="fixed inset-0 m-auto max-h-[85dvh] w-[calc(100%-2rem)] max-w-2xl overflow-y-auto rounded-3xl border border-border bg-background p-0 text-foreground shadow-2xl backdrop:bg-black/70 backdrop:backdrop-blur-sm">
      <div className="flex items-start justify-between gap-4 border-b border-border p-5 sm:p-6">
        <div><h2 id="library-sync-title" className="text-xl font-bold">Sincronizaciones</h2><p className="mt-1 text-sm text-muted-foreground">{running ? "Podés minimizar este panel y seguir usando la app. Si cerrás o dejás esta pestaña, se pausa después de la tanda actual y retoma al volver." : "Los cambios se guardan primero en AniTrack. Enviá los pendientes cuando quieras."}</p></div>
        <button type="button" onClick={minimize} aria-label="Minimizar panel de sincronización" className="cursor-pointer rounded-xl border border-border p-2 transition hover:bg-muted"><span className="material-symbols-outlined block">remove</span></button>
      </div>
      <div className="space-y-5 p-5 sm:p-6">
        <section className="rounded-2xl border border-border p-4">
          <h3 className="font-bold">Nueva sincronización</h3>
          <label className="mt-3 block text-sm">Tipo de sincronización<select value={mode} onChange={event => setMode(event.target.value as "pending" | "full")} className="ml-2 rounded-lg border border-border bg-card p-2"><option value="pending">Enviar cambios pendientes</option><option value="full">Comparar e importar biblioteca completa</option></select></label>
          <p className="mt-2 text-sm text-muted-foreground">Favoritos, eliminaciones y progreso se acumulan en Supabase. Enviar pendientes aplica solo el último estado de cada serie, por tandas mientras la app está visible. La comparación completa también importa series remotas.</p>
          <div className="mt-3 text-sm"><p className="mb-2">Plataforma</p><Dropdown ariaLabel="Plataforma de sincronización" value={provider} disabled={busy} onChange={(value) => { setProvider(value as SyncProvider); setError(""); }} options={[{ value: "anilist", label: "AniList" }, { value: "myanimelist", label: "MyAnimeList" }]} className="!w-full" buttonClassName="!w-full rounded-xl bg-card py-3" menuClassName="!w-full" /></div>
          <div className="my-4 flex gap-6">{(["anime", "manga"] as const).map((type) => <label key={type} className="flex cursor-pointer items-center gap-2 text-sm"><input type="checkbox" checked={selection[type]} disabled={busy} onChange={(event) => setSelection((current) => ({ ...current, [type]: event.target.checked }))} className="size-4 accent-primary" />{type === "anime" ? "Anime" : "Manga"}</label>)}</div>
          <p className="text-xs text-muted-foreground">Se comparan tus bibliotecas y se aplican solo las diferencias. No se eliminan favoritos. Mantené la app abierta y visible hasta terminar; el avance se guarda para retomarlo después.</p>
          {error && <p role="alert" className="mt-3 text-sm text-red-400">{error}</p>}
          <div className="mt-4 flex justify-end"><button type="button" disabled={busy || running || (!selection.anime && !selection.manga)} onClick={() => void mutate("/api/library/sync", { provider, mode, ...selection })} className="cursor-pointer rounded-xl bg-primary px-4 py-2 text-sm font-bold text-primary-foreground disabled:cursor-not-allowed disabled:opacity-50">{busy ? "Procesando…" : selectedJob?.status === "cancelled" || selectedJob?.status === "error" ? "Reevaluar y sincronizar" : `Sincronizar con ${names[provider]}`}</button></div>
          {running && <p className="mt-2 text-right text-xs text-muted-foreground">Esperá o cancelá el trabajo activo para iniciar otro.</p>}
        </section>
        {connectionLost && <p role="status" className="text-sm text-amber-500">No pudimos actualizar el estado. Mostramos el último avance conocido.</p>}
        {runningJobs.length > 0 && <section aria-labelledby="active-sync-title" className="space-y-3"><h3 id="active-sync-title" className="text-sm font-bold text-foreground">En curso</h3>{runningJobs.map(renderJob)}</section>}
        {finishedJobs.length > 0 && <details className="group rounded-2xl border border-border"><summary className="flex cursor-pointer list-none items-center justify-between gap-3 p-4 text-sm font-semibold text-muted-foreground transition hover:text-foreground"><span>Últimos resultados ({finishedJobs.length})</span><span aria-hidden="true" className="material-symbols-outlined text-lg transition-transform group-open:rotate-180">expand_more</span></summary><div className="space-y-3 px-4 pb-4"><p className="text-xs text-muted-foreground">Último resultado de cada plataforma.</p>{finishedJobs.map(renderJob)}</div></details>}

      </div>
      <div className="flex justify-end border-t border-border px-6 py-4"><button type="button" onClick={minimize} className="cursor-pointer rounded-xl border border-border px-4 py-2 text-sm font-semibold hover:bg-muted">Minimizar</button></div>
    </dialog>
  </SyncContext.Provider>;
}

export default function LibrarySyncButton({ provider }: { provider: SyncProvider }) {
  const context = useContext(SyncContext);
  if (!context) return null;
  const running = context.jobs.some((job) => job.provider === provider && active(job));
  return <button type="button" onClick={() => context.open(provider)} className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-primary/30 bg-primary/10 px-4 py-2.5 text-sm font-bold text-primary transition hover:bg-primary/20"><span className={`material-symbols-outlined text-lg ${running ? "animate-spin" : ""}`}>sync</span>{running ? `Ver progreso de ${names[provider]}` : `Sincronizar con ${names[provider]}`}</button>;
}
