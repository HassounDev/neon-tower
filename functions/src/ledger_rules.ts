import economyJson from "./economy.json";
import { Wallet, addToWallet, isDaily, isRun } from "./ledger";

/** One line of the app's wallet history, as sent by the device. */
export interface ClientLine {
  id: string;
  kind: string;
  coinsDelta: number;
  gemsDelta: number;
  sourceRef: string;
  /** Device time, milliseconds. */
  createdAt: number;
}

interface Amount {
  coins: number;
  gems: number;
}

const { economies, levelsPerWorld, caps, secondChancesPerRun } = economyJson;
const skins: Record<string, Amount> = economyJson.skins;
type Economy = (typeof economies)[number];

const DAY_MS = 24 * 60 * 60 * 1000;
export const MAX_LINES = 200;

/** Types and sizes only; null when it can't be a line of the app. */
export function parseLine(raw: unknown): ClientLine | null {
  if (typeof raw !== "object" || raw === null) return null;
  const r = raw as Record<string, unknown>;
  const text = (v: unknown, max: number): v is string =>
    typeof v === "string" && v.length > 0 && v.length <= max;
  const amount = (v: unknown): v is number =>
    Number.isSafeInteger(v) && Math.abs(v as number) <= 1_000_000;
  // No "/" and no leading "." or "__": the id becomes a document name.
  if (!text(r.id, 100) || !/^[a-z]+:[\w.:-]+$/.test(r.id)) return null;
  if (!text(r.kind, 20) || !text(r.sourceRef, 100)) return null;
  if (!amount(r.coinsDelta) || !amount(r.gemsDelta)) return null;
  if (!Number.isSafeInteger(r.createdAt)) return null;
  return {
    id: r.id,
    kind: r.kind,
    coinsDelta: r.coinsDelta,
    gemsDelta: r.gemsDelta,
    sourceRef: r.sourceRef,
    createdAt: r.createdAt as number,
  };
}

const worldOf = (levelId: string): number | null => {
  const m = /^w([1-9])-l(\d\d)$/.exec(levelId);
  if (!m) return null;
  const world = Number(m[1]);
  const level = Number(m[2]);
  return level >= 1 && level <= (levelsPerWorld[world - 1] ?? 0) ? world : null;
};

/** The amounts the app may write under this id, one per known economy. */
function allowed(line: ClientLine, e: Economy): Amount[] {
  const [prefix, ...rest] = line.id.split(":");
  switch (`${prefix}/${line.kind}`) {
    case "level/reward": {
      const [levelId, what] = rest;
      const world = rest.length === 2 ? worldOf(levelId) : null;
      if (world === null) return [];
      if (what === "first") return [{ coins: e.levelFirstClearCoinsPerWorld * world, gems: 0 }];
      if (/^star[123]$/.test(what)) return [{ coins: e.levelStarCoins, gems: 0 }];
      return what === "3stars" ? [{ coins: 0, gems: e.levelThreeStarGems }] : [];
    }
    case "milestone/milestone": {
      const [counter, threshold] = rest;
      const list =
        counter === "infinity"
          ? e.infinityMilestones
          : counter === "stars"
            ? e.starMilestones
            : [];
      return rest.length === 2
        ? list.filter((m) => `${m.threshold}` === threshold)
        : [];
    }
    case "daily/daily": {
      const day = /^day([1-7])$/.exec(line.sourceRef);
      return day ? [e.dailyRewards[Number(day[1]) - 1]] : [];
    }
    case "exchange/exchange": {
      const gems = -line.gemsDelta;
      return gems > 0 && gems % e.exchangeStepGems === 0
        ? [{ coins: gems * e.coinsPerGem, gems: -gems }]
        : [];
    }
    case "spend/spend": {
      if (line.sourceRef !== "second-chance") return [];
      return Array.from({ length: secondChancesPerRun }, (_, used) => {
        const factor = e.secondChancePriceGrowth ** used;
        return [
          { coins: -e.secondChanceCoins * factor, gems: 0 },
          { coins: 0, gems: -e.secondChanceGems * factor },
        ];
      }).flat();
    }
    case "item/spend": {
      const itemId = rest.join(":");
      const price = Object.prototype.hasOwnProperty.call(skins, itemId)
        ? skins[itemId]
        : undefined;
      return price ? [{ coins: -price.coins, gems: -price.gems }] : [];
    }
    default:
      return [];
  }
}

/** A real date, not in the future anywhere on Earth. */
export function isPastDay(day: string, now: Date): boolean {
  const date = new Date(`${day}T00:00:00Z`);
  return (
    /^\d{4}-\d\d-\d\d$/.test(day) &&
    !Number.isNaN(date.getTime()) &&
    date.toISOString().startsWith(day) &&
    date.getTime() <= now.getTime() + 14 * 60 * 60 * 1000
  );
}

export interface Context {
  now: Date;
  /** Server time: a changed clock on the device can't raise the caps. */
  accountCreatedAt: Date;
}

/**
 * Why [line] can't be written now, or null. The caps grow with the age of the
 * account, so days played offline are never lost: a line above them is
 * accepted later.
 */
export function holdReason(line: ClientLine, wallet: Wallet, c: Context): string | null {
  const days =
    Math.max(0, (c.now.getTime() - c.accountCreatedAt.getTime()) / DAY_MS) + caps.graceDays;
  if (isRun(line.id)) {
    const known = line.sourceRef === "infinity" || worldOf(line.sourceRef) !== null;
    if (line.kind !== "reward" || line.gemsDelta !== 0 || line.coinsDelta <= 0 || !known) {
      return "unknown";
    }
    if (line.coinsDelta > caps.coinsPerRun) return "run cap";
    return wallet.runCoins + line.coinsDelta > Math.floor(days * caps.runCoinsPerDay)
      ? "daily cap"
      : null;
  }
  const matches = economies.some((e) =>
    allowed(line, e).some(
      // `===` treats -0 and 0 as equal.
      (a) => a.coins === line.coinsDelta && a.gems === line.gemsDelta,
    ),
  );
  if (!matches) return "unknown";
  if (isDaily(line.id)) {
    const day = line.id.slice("daily:".length);
    if (!isPastDay(day, c.now)) return "date";
    const oldest = c.accountCreatedAt.getTime() - (caps.graceDays + 1) * DAY_MS;
    if (new Date(`${day}T00:00:00Z`).getTime() < oldest) return "date";
    const weekly = Math.max(...economies.flatMap((e) => e.dailyRewards.map((r) => r.gems)));
    if (line.gemsDelta > 0 && wallet.dailyGems + line.gemsDelta > weekly * Math.floor(days / 7)) {
      return "daily cap";
    }
  }
  if (
    (line.coinsDelta < 0 && wallet.coins + line.coinsDelta < 0) ||
    (line.gemsDelta < 0 && wallet.gems + line.gemsDelta < 0)
  ) {
    return "funds";
  }
  return null;
}

/**
 * Sorts new lines, in the order they happened, into accepted and held (id →
 * reason). A spend can use what an earlier line of the same call earned.
 */
export function judge(
  lines: readonly ClientLine[],
  wallet: Wallet,
  context: Context,
): { accepted: ClientLine[]; held: Record<string, string> } {
  const running = { ...wallet };
  const accepted: ClientLine[] = [];
  const held: Record<string, string> = {};
  for (const line of lines) {
    const reason = holdReason(line, running, context);
    if (reason) {
      held[line.id] = reason;
    } else {
      addToWallet(running, line);
      accepted.push(line);
    }
  }
  return { accepted, held };
}
