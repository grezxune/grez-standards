/**
 * What this browser remembers about the install offer, in one localStorage key so a reset is one
 * delete. The installed app keeps its own storage on iOS, so this only ever describes this browser.
 */
export interface InstallMemory {
  /** When the person first reached a moment worth offering the app after, such as finishing a game. */
  engagedAt: number | null;
  /** How many times the person said Not now, or closed the browser's install dialog. */
  notNow: number;
  /** The offer stays hidden until this time. */
  hiddenUntil: number | null;
  /** When this browser installed the app. */
  installedAt: number | null;
}

const DAY_MS = 24 * 60 * 60 * 1000;

/** How long one Not now hides the offer. */
export const SNOOZE_MS = 30 * DAY_MS;

/** After this many Not nows the offer stops for good in this browser. */
export const NOT_NOW_LIMIT = 3;

export const EMPTY_MEMORY: InstallMemory = { engagedAt: null, notNow: 0, hiddenUntil: null, installedAt: null };

const KEY = "app:install";

function time(value: unknown): number | null {
  return typeof value === "number" && Number.isFinite(value) && value > 0 ? value : null;
}

/** Reads a stored value. Anything missing or malformed reads as a fresh browser. */
export function parseMemory(raw: string | null): InstallMemory {
  if (!raw) return EMPTY_MEMORY;
  try {
    const value: unknown = JSON.parse(raw);
    if (typeof value !== "object" || value === null) return EMPTY_MEMORY;
    const record = value as Record<string, unknown>;
    const notNow = typeof record.notNow === "number" && Number.isInteger(record.notNow) && record.notNow > 0 ? record.notNow : 0;
    return {
      engagedAt: time(record.engagedAt),
      notNow,
      hiddenUntil: time(record.hiddenUntil),
      installedAt: time(record.installedAt),
    };
  } catch {
    return EMPTY_MEMORY;
  }
}

/** The person reached a moment worth offering the app after. The first one counts. */
export function noteEngaged(memory: InstallMemory, now: number): InstallMemory {
  return memory.engagedAt === null ? { ...memory, engagedAt: now } : memory;
}

function snoozed(memory: InstallMemory, now: number): boolean {
  return memory.hiddenUntil !== null && memory.hiddenUntil > now;
}

/**
 * The person said Not now, or closed the browser's install dialog without installing. A second
 * call inside the snooze, such as a double tap, changes nothing, so it never costs an extra strike.
 */
export function noteNotNow(memory: InstallMemory, now: number): InstallMemory {
  if (snoozed(memory, now)) return memory;
  return { ...memory, notNow: memory.notNow + 1, hiddenUntil: now + SNOOZE_MS };
}

/**
 * The person read the steps and tapped Done. They likely added the app, which no browser reports,
 * so the offer stays away three times as long as after a Not now. It still counts as one.
 */
export function noteStepsDone(memory: InstallMemory, now: number): InstallMemory {
  if (snoozed(memory, now)) return memory;
  return { ...memory, notNow: memory.notNow + 1, hiddenUntil: now + 3 * SNOOZE_MS };
}

/** The browser installed the app. */
export function noteInstalled(memory: InstallMemory, now: number): InstallMemory {
  return { ...memory, installedAt: memory.installedAt ?? now };
}

const listeners = new Set<() => void>();
let cached: InstallMemory | null = null;

function read(): InstallMemory {
  if (cached) return cached;
  try {
    cached = parseMemory(window.localStorage.getItem(KEY));
  } catch {
    cached = EMPTY_MEMORY;
  }
  return cached;
}

function onStorage(event: StorageEvent) {
  if (event.key !== KEY && event.key !== null) return;
  cached = null;
  listeners.forEach((listener) => listener());
}

/**
 * An external store for useSyncExternalStore. Another tab's change arrives through the storage
 * event, so two open tabs never disagree about a Not now.
 */
export const installMemory = {
  subscribe(listener: () => void) {
    if (listeners.size === 0) window.addEventListener("storage", onStorage);
    listeners.add(listener);
    return () => {
      listeners.delete(listener);
      if (listeners.size === 0) window.removeEventListener("storage", onStorage);
    };
  },
  get: read,
  getServer: () => EMPTY_MEMORY,
  update(change: (memory: InstallMemory) => InstallMemory) {
    const next = change(read());
    if (next === cached) return;
    cached = next;
    try {
      window.localStorage.setItem(KEY, JSON.stringify(next));
    } catch {
      // Private mode or blocked storage. The change holds until the page reloads.
    }
    listeners.forEach((listener) => listener());
  },
};

/** Call at a moment worth offering the app after, such as the end of a game. Safe to call often. */
export function markInstallMoment() {
  installMemory.update((memory) => noteEngaged(memory, Date.now()));
}
