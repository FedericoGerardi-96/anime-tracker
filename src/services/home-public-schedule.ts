import "server-only";
import { parsePublicHomeAirings, type PublicHomeAiring } from "@/lib/home-airing";
import { providerRead } from "@/services/provider-request";

const MAX_PAGES = 4;
const CACHE_SECONDS = 1800;

export async function getHomePublicSchedule() {
  // The bucket is part of the cache key: every visitor shares it until it changes.
  const now = Math.floor(Date.now() / 1000 / CACHE_SECONDS) * CACHE_SECONDS;
  const start = now - 27 * 60 * 60;
  const end = now + 27 * 60 * 60;
  const events: PublicHomeAiring[] = [];
  let incomplete = true;
  // AniList charges quota per root field, so ask for each page only when it exists.
  for (let page = 1; incomplete && page <= MAX_PAGES; page++) {
    const result = await providerRead<unknown>("anilist", "home-public-airing", "https://graphql.anilist.co", {
      method: "POST",
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({
        query: `query ($start: Int!, $end: Int!, $page: Int!) { p1: Page(page: $page, perPage: 50) { pageInfo { hasNextPage } airingSchedules(airingAt_greater: $start, airingAt_lesser: $end, sort: TIME) { id airingAt episode media { idMal isAdult title { english romaji } coverImage { medium } } } } }`,
        variables: { start, end, page },
      }),
      next: { revalidate: CACHE_SECONDS },
    });
    const parsed = parsePublicHomeAirings(result, 1);
    events.push(...parsed.events);
    incomplete = parsed.incomplete;
  }
  return { events, incomplete, start, end };
}
