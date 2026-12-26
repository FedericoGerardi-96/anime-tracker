import "server-only";
import { cache } from "react";
import { getAuthenticatedUser } from "@/services/supabase";
import { getFavoriteMalIds } from "@/services/favorites";
import { getHomePublicSchedule } from "@/services/home-public-schedule";
import { getHomeWatching } from "@/services/home-watching";
import { providerRead } from "@/services/provider-request";
import { parsePersonalNextAirings, type PersonalNextAiring } from "@/lib/home-airing";

const PAGE_SIZE = 50;
const CACHE_SECONDS = 1800;

// Both home sections share this request-scoped lookup: a single AniList read per visit.
export const getHomeNextAirings = cache(async () => {
  const user = await getAuthenticatedUser();
  if (!user) throw new Error("Sesión no disponible");
  const [favoriteIds, watching] = await Promise.all([getFavoriteMalIds(user.id), getHomeWatching()]);
  const { next, nextUnavailable } = await getPersonalNextAirings([...favoriteIds, ...watching.watchingIds], true);
  return { favoriteIds: new Set(favoriteIds), next, nextUnavailable };
});

export async function getHomePersonalSchedule() {
  const schedulePromise = getHomePublicSchedule().catch(() => null);
  const { favoriteIds, next, nextUnavailable } = await getHomeNextAirings();
  if (!favoriteIds.size) return { empty: true, schedule: null, next: [] as PersonalNextAiring[], nextUnavailable: false };
  const schedule = await schedulePromise;
  return {
    empty: false,
    schedule: schedule && { ...schedule, events: schedule.events.filter((event) => event.malId !== null && favoriteIds.has(event.malId)) },
    next: next.filter((event) => !event.isAdult && favoriteIds.has(event.id)),
    nextUnavailable,
  };
}

/**
 * AniList charges its per-minute quota for every root field, aliases included: 25 aliased
 * `Page` fields cost 25 of the 30 available. Filter by `idMal_in` in one field instead, and
 * leave out finished titles so a whole library usually fits in the first page.
 *
 * The response is public airing data and the cache key is the exact ID list, so an entry only
 * matches the same library. The time bucket in the query avoids serving a stale entry after
 * a long pause (Next.js would return it once while revalidating).
 */
export async function getPersonalNextAirings(libraryIds: ReadonlyArray<number>, includeAdult = false) {
  const ids = [...new Set(libraryIds.filter((id) => Number.isSafeInteger(id) && id > 0))].sort((a, b) => a - b);
  const next: PersonalNextAiring[] = [];
  let nextUnavailable = false;
  if (!ids.length) return { next, nextUnavailable };
  const bucket = Math.floor(Date.now() / (CACHE_SECONDS * 1000));
  const query = `# ${bucket}
query ($ids: [Int], $page: Int) { Page(page: $page, perPage: ${PAGE_SIZE}) { pageInfo { hasNextPage } media(idMal_in: $ids, type: ANIME, status_not_in: [FINISHED, CANCELLED], sort: ID) { idMal isAdult season seasonYear title { english romaji } coverImage { medium } nextAiringEpisode { airingAt episode } } } }`;
  try {
    for (let page = 1, hasNextPage = true; hasNextPage; page++) {
      const result = await providerRead<unknown>("anilist", "personal-airing", "https://graphql.anilist.co", {
        method: "POST", headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify({ query, variables: { ids, page } }), next: { revalidate: CACHE_SECONDS },
      });
      const parsed = parsePersonalNextAirings(result, ids);
      next.push(...parsed.events);
      hasNextPage = parsed.hasNextPage;
    }
  } catch {
    nextUnavailable = true;
  }
  return { next: includeAdult ? next : next.filter((event) => !event.isAdult), nextUnavailable };
}
