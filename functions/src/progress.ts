import { isDeepStrictEqual } from "node:util";

import { DocumentData, Firestore } from "firebase-admin/firestore";

import { MERGES } from "./account_merge";
import economyJson from "./economy.json";
import { isPastDay } from "./ledger_rules";

/** What one installation of the app added to the lifetime statistics. */
export interface Stats {
  runs: number;
  blocks: number;
  perfects: number;
  bestCombo: number;
  playTimeMs: number;
}

export interface Daily {
  /** Local day of the last claim, yyyy-mm-dd. */
  lastClaim: string;
  /** 1–7. */
  streak: number;
}

/** `users/{uid}/progress/current` (docs/PHASE4_PLAN.md §4). */
export interface Progress {
  levels: Record<string, number>;
  infinityBest: number;
  /**
   * Per installation: each one only raises its own counters, so the total is
   * right however often and in whatever order they are sent.
   */
  stats: Record<string, Stats>;
  equippedSkin: string | null;
  daily: Daily | null;
}

/** What a device sends. */
export interface Snapshot {
  device: string;
  levels: Record<string, number>;
  infinityBest: number;
  stats: Stats;
  equippedSkin: string;
  /** The player chose the skin since the last sync of this account. */
  skinChanged: boolean;
  daily: Daily | null;
}

const STAT_KEYS = ["runs", "blocks", "perfects", "bestCombo", "playTimeMs"] as const;
const MAX_DEVICES = 50;
const zero = (): Stats => ({ runs: 0, blocks: 0, perfects: 0, bestCombo: 0, playTimeMs: 0 });

export const emptyProgress = (): Progress => ({
  levels: {},
  infinityBest: 0,
  stats: {},
  equippedSkin: null,
  daily: null,
});

/** Every level in play order. */
export const levelOrder: string[] = economyJson.levelsPerWorld.flatMap((count, w) =>
  Array.from({ length: count }, (_, l) => `w${w + 1}-l${`${l + 1}`.padStart(2, "0")}`),
);

const isObject = (v: unknown): v is Record<string, unknown> =>
  typeof v === "object" && v !== null && !Array.isArray(v);
const isCount = (v: unknown): v is number =>
  Number.isSafeInteger(v) && (v as number) >= 0 && (v as number) <= 1e12;

/** Types and sizes; null when it can't come from the app. */
export function parseSnapshot(raw: unknown): Snapshot | null {
  if (!isObject(raw)) return null;
  const { device, levels, infinityBest, stats, equippedSkin, skinChanged, daily } = raw;
  if (typeof device !== "string" || !/^[0-9a-f]{32}$/.test(device)) return null;
  if (!isObject(levels) || Object.keys(levels).length > 1000) return null;
  if (!Object.values(levels).every((s) => isCount(s) && s <= 3)) return null;
  if (!isCount(infinityBest) || !isObject(stats)) return null;
  if (!STAT_KEYS.every((k) => isCount(stats[k]))) return null;
  if (typeof equippedSkin !== "string" || typeof skinChanged !== "boolean") return null;
  let parsedDaily: Daily | null = null;
  if (daily != null) {
    if (!isObject(daily)) return null;
    const { lastClaim, streak } = daily;
    if (typeof lastClaim !== "string" || !isCount(streak) || streak < 1 || streak > 7) return null;
    parsedDaily = { lastClaim, streak };
  }
  return {
    device,
    levels: levels as Record<string, number>,
    infinityBest,
    stats: Object.fromEntries(STAT_KEYS.map((k) => [k, stats[k]])) as unknown as Stats,
    equippedSkin,
    skinChanged,
    daily: parsedDaily,
  };
}

/**
 * The latest claim counts. When the other one was made the day before, the
 * streak continues from it: a day claimed on a new iPhone doesn't break it.
 */
export function mergeDaily(a: Daily | null, b: Daily | null): Daily | null {
  if (!a || !b) return a ?? b;
  if (a.lastClaim === b.lastClaim) return a.streak >= b.streak ? a : b;
  const [first, last] = a.lastClaim < b.lastClaim ? [a, b] : [b, a];
  const next = new Date(`${first.lastClaim}T00:00:00Z`);
  next.setUTCDate(next.getUTCDate() + 1);
  return next.toISOString().slice(0, 10) === last.lastClaim
    ? { lastClaim: last.lastClaim, streak: Math.max(last.streak, (first.streak % 7) + 1) }
    : last;
}

/**
 * Two progresses of the same player: the best of each, nothing decreases.
 * [base] wins where there is no better one (equipped skin).
 */
export function mergeProgress(base: Progress, other: Progress): Progress {
  const levels: Record<string, number> = {};
  for (const id of levelOrder) {
    const stars = Math.max(base.levels[id] ?? 0, other.levels[id] ?? 0);
    // Levels open one after the other: what follows a gap can't be real.
    if (stars === 0) break;
    levels[id] = stars;
  }
  const stats: Record<string, Stats> = { ...base.stats };
  for (const [device, theirs] of Object.entries(other.stats)) {
    if (!(device in stats) && Object.keys(stats).length >= MAX_DEVICES) continue;
    const mine = stats[device] ?? zero();
    stats[device] = Object.fromEntries(
      STAT_KEYS.map((k) => [k, Math.max(mine[k], theirs[k])]),
    ) as unknown as Stats;
  }
  return {
    levels,
    infinityBest: Math.max(base.infinityBest, other.infinityBest),
    stats,
    equippedSkin: base.equippedSkin ?? other.equippedSkin,
    daily: mergeDaily(base.daily, other.daily),
  };
}

/** The account's progress after a device sent its own. */
export function withSnapshot(stored: Progress, s: Snapshot, now: Date): Progress {
  const knownSkin =
    s.equippedSkin === "skin.neon" ||
    Object.prototype.hasOwnProperty.call(economyJson.skins, s.equippedSkin);
  const merged = mergeProgress(stored, {
    levels: s.levels,
    infinityBest: s.infinityBest <= economyJson.caps.infinityBest ? s.infinityBest : 0,
    stats: { [s.device]: s.stats },
    equippedSkin: knownSkin ? s.equippedSkin : null,
    // A claim dated in the future would block the daily reward everywhere.
    daily: s.daily && isPastDay(s.daily.lastClaim, now) ? s.daily : null,
  });
  return s.skinChanged && knownSkin ? { ...merged, equippedSkin: s.equippedSkin } : merged;
}

/** Statistics of every other installation together. */
export function othersOf(progress: Progress, device: string): Stats {
  const total = zero();
  for (const [id, stats] of Object.entries(progress.stats)) {
    if (id === device) continue;
    for (const k of STAT_KEYS) {
      total[k] = k === "bestCombo" ? Math.max(total[k], stats[k]) : total[k] + stats[k];
    }
  }
  return total;
}

export const progressRef = (db: Firestore, uid: string) =>
  db.collection("users").doc(uid).collection("progress").doc("current");

export const readProgress = (data: DocumentData | undefined): Progress => {
  if (!data) return emptyProgress();
  const { levels, infinityBest, stats, equippedSkin, daily } = data as Progress;
  return { levels, infinityBest, stats, equippedSkin, daily };
};

export interface ProgressResult {
  uid: string;
  levels: Record<string, number>;
  infinityBest: number;
  otherStats: Stats;
  equippedSkin: string | null;
  daily: Daily | null;
}

/** Merges the device's progress into the account's and returns the result. */
export async function syncProgress(
  db: Firestore,
  uid: string,
  snapshot: Snapshot,
  now: Date = new Date(),
): Promise<ProgressResult> {
  const progress = await db.runTransaction(async (t) => {
    const merge = await t.get(db.collection(MERGES).doc(uid));
    if (merge.data()?.status === "merged") throw new Error("account was merged");
    const doc = await t.get(progressRef(db, uid));
    const stored = readProgress(doc.data());
    const next = withSnapshot(stored, snapshot, now);
    if (!doc.exists || !isDeepStrictEqual(stored, next)) {
      t.set(progressRef(db, uid), { ...next, updatedAt: now });
    }
    return next;
  });
  return {
    uid,
    levels: progress.levels,
    infinityBest: progress.infinityBest,
    otherStats: othersOf(progress, snapshot.device),
    equippedSkin: progress.equippedSkin,
    daily: progress.daily,
  };
}
