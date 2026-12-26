import "server-only";
import { cache } from "react";
import { slugify } from "@/lib/utils";
import type { HomeAiringTime } from "@/lib/home-airing";
import { getHomeNextAirings } from "@/services/home-personal-schedule";
import { getHomeWatching } from "@/services/home-watching";

// Reuses the library lookup of the schedule panel; it never queries AniList on its own.
export const getHomeWatchingAirings = cache(async (): Promise<{ events: HomeAiringTime[]; unavailable: boolean }> => {
  const { signedIn, items, error } = await getHomeWatching();
  if (error) return { events: [], unavailable: true };
  if (!signedIn || !items.length) return { events: [], unavailable: false };
  try {
    const { next, nextUnavailable } = await getHomeNextAirings();
    const airings = new Map(next.map((event) => [event.id, event]));
    const events = items.flatMap(({ media }) => {
      const airing = airings.get(media.mal_id);
      return airing ? [{ id: media.mal_id, title: media.title, href: `/anime/${media.mal_id}-${slugify(media.title)}`, episode: airing.episode, airingAt: airing.airingAt }] : [];
    });
    return { events, unavailable: nextUnavailable };
  } catch {
    return { events: [], unavailable: true };
  }
});
