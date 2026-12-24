import { DATASETS, parseTier, sourceFor, type Dataset, type Source, type Tier } from "./datasets";
import { McpClient, McpError } from "./mcp";

export const SOURCE = { name: "Artificial Analysis", url: "https://artificialanalysis.ai" };

export interface Snapshot {
  source: typeof SOURCE;
  updatedAt: string;
  tier: Tier | null;
  version: string | null;
  data: unknown[];
}

/** Bookkeeping for one dataset. Kept in a single KV entry for all datasets. */
export interface DatasetState {
  status: "ok" | "plan" | "error";
  updatedAt: string | null;
  attemptedAt: string;
  /** The key's plan, as the server last reported it. */
  tier?: Tier | null;
  /** Models only: when the last successful check for new ones was. */
  checkedAt?: string;
  /** Models only: rows on a full page, as the server last reported it. */
  pageSize?: number;
}
export type State = Record<string, DatasetState>;

export interface Store {
  get(key: string): Promise<string | null>;
  put(key: string, value: string): Promise<void>;
}

export const STATE_KEY = "state";
export const QUOTA_KEY = "quota";
export const snapshotKey = (id: string) => `snapshot:${id}`;

const HOUR = 3_600_000;
const MAX_PAGES = 20;
const MAX_CHARS = 75_000;
// Cron runs jitter by a few seconds. Without slack a refresh would slip a whole run.
const SLACK = 5 * 60_000;

export async function readState(store: Store): Promise<State> {
  const raw = await store.get(STATE_KEY);
  return raw ? (JSON.parse(raw) as State) : {};
}

/** Makes a dataset due on the next run. */
const DUE_NOW = new Date(0).toISOString();

/**
 * Decides whether a dataset must be read in full now. That takes 26 calls on the Free
 * plan (3 for each of the 5 pages of models, 11 for media) out of 100 a day, and the
 * checks for new models take 96. See `run` for how they share the budget.
 */
export function isDue(state: DatasetState | undefined, now: number, refreshHours: number): boolean {
  if (!state) return true;
  const wait = state.status === "ok" ? refreshHours : state.status === "plan" ? 24 : Math.min(refreshHours / 2, 6);
  return now - Date.parse(state.attemptedAt) >= wait * HOUR - SLACK;
}

const ENVELOPE_FIELDS = ["tier", "pagination", "intelligence_index_version"];

type Row = Record<string, unknown>;
const isObject = (value: unknown): value is Row =>
  typeof value === "object" && value !== null && !Array.isArray(value);

/** Joins two views of the same row that hold different fields. */
export function merge(a: unknown, b: unknown): unknown {
  if (Array.isArray(a) && Array.isArray(b)) {
    if (a.length !== b.length) throw new McpError("upstream", "The data changed while it was being read");
    return a.map((item, i) => merge(item, b[i]));
  }
  if (!isObject(a) || !isObject(b)) return b ?? a;
  const joined: Row = { ...a };
  for (const [key, value] of Object.entries(b)) joined[key] = key in joined ? merge(joined[key], value) : value;
  return joined;
}

/** Drops nulls and what they leave empty. Most models have few measurements. */
export function compact(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(compact).filter((item) => item !== undefined);
  if (!isObject(value)) return value ?? undefined;
  const entries = Object.entries(value)
    .map(([key, item]) => [key, compact(item)] as const)
    .filter(([, item]) => item !== undefined);
  return entries.length ? Object.fromEntries(entries) : undefined;
}

/** Reads one page, in as many calls as it takes to stay under the size limit. */
async function fetchPage(client: McpClient, dataset: Dataset, source: Source, page: number) {
  const envelope: Row = {};
  let rows: Map<unknown, Row> | null = null;
  // The groups that fit. Groups that do not are split in two and queued again.
  const queue: (string[] | undefined)[] = source.groups ? [...source.groups] : [undefined];
  while (queue.length > 0) {
    const group = queue.shift();
    let reply: Row;
    try {
      reply = await client.call(source.tool, {
        ...(dataset.modality && { modality: dataset.modality }),
        ...(page > 1 && { query: { page } }),
        // The first call also asks for the details about the page itself.
        ...(group && { fields: [...(rows ? [] : ENVELOPE_FIELDS), "data.id", ...group.map((f) => `data.${f}`)] }),
        limit_chars: MAX_CHARS,
      });
    } catch (error) {
      if (!(error instanceof McpError && error.kind === "too_large" && group && group.length > 1)) throw error;
      const half = Math.ceil(group.length / 2);
      queue.unshift(group.slice(0, half), group.slice(half));
      continue;
    }
    const { data, ...details } = reply;
    const found = new Map((data as unknown[]).filter(isObject).map((row) => [row.id, row]));
    if (!rows) {
      Object.assign(envelope, details);
      rows = found;
    } else {
      for (const [id, row] of rows) if (found.has(id)) rows.set(id, merge(row, found.get(id)) as Row);
    }
  }
  return { envelope, rows: [...(rows?.values() ?? [])] };
}

async function fetchAll(client: McpClient, dataset: Dataset, source: Source, now: number): Promise<Snapshot> {
  const data: Row[] = [];
  let tier: Tier | null = null;
  let version: string | null = null;
  for (let page = 1; page <= MAX_PAGES; page++) {
    const { envelope, rows } = await fetchPage(client, dataset, source, page);
    data.push(...rows);
    tier = parseTier(envelope.tier) ?? tier;
    if (envelope.intelligence_index_version != null) version = String(envelope.intelligence_index_version);
    if (!(envelope.pagination as { has_more?: boolean } | undefined)?.has_more) break;
  }
  // Never replace good data with an empty list.
  if (data.length === 0) throw new McpError("upstream", `${source.tool} returned no rows`);
  return { source: SOURCE, updatedAt: new Date(now).toISOString(), tier, version, data: compact(data) as unknown[] };
}

/** Reads a dataset with the best tool the plan covers. Refused calls also use quota. */
export async function fetchDataset(client: McpClient, dataset: Dataset, tier: Tier, now: number): Promise<Snapshot> {
  const source = sourceFor(dataset, tier);
  if (!source) throw new McpError("plan", `${dataset.id} needs a higher plan than ${tier}`);
  let snapshot: Snapshot;
  try {
    snapshot = await fetchAll(client, dataset, source, now);
  } catch (error) {
    // The plan was downgraded. Use what the Free plan has, if anything.
    const free = sourceFor(dataset, "free");
    if (!(error instanceof McpError && error.kind === "plan") || !free || free === source) throw error;
    return fetchAll(client, dataset, free, now);
  }
  // The reply names the key's plan, so an upgrade shows up here.
  const better = snapshot.tier ? sourceFor(dataset, snapshot.tier) : source;
  return better && better.tier !== source.tier && snapshot.tier !== tier
    ? fetchAll(client, dataset, better, now)
    : snapshot;
}

export async function refresh(client: McpClient, store: Store, refreshHours: number, now = Date.now()): Promise<State> {
  const state = await readState(store);
  for (const dataset of DATASETS) {
    const previous = state[dataset.id];
    if (!isDue(previous, now, refreshHours)) continue;
    const attemptedAt = new Date(now).toISOString();
    try {
      const snapshot = await fetchDataset(client, dataset, state.models?.tier ?? "free", now);
      await store.put(snapshotKey(dataset.id), JSON.stringify(snapshot));
      state[dataset.id] = { ...previous, status: "ok", updatedAt: snapshot.updatedAt, attemptedAt, tier: snapshot.tier };
    } catch (error) {
      const kind = error instanceof McpError ? error.kind : "upstream";
      if (kind !== "plan") {
        console.error(`refresh ${dataset.id} failed (${kind}): ${error instanceof Error ? error.message : error}`);
      }
      state[dataset.id] = {
        ...previous,
        status: kind === "plan" ? "plan" : "error",
        updatedAt: previous?.updatedAt ?? null,
        // A rejected key costs no quota, so try again on the next run.
        attemptedAt: kind === "auth" ? DUE_NOW : attemptedAt,
      };
      // A bad key or an empty quota fails every dataset. Stop instead of burning calls.
      if (kind === "auth" || kind === "rate_limit") break;
    }
  }
  await store.put(STATE_KEY, JSON.stringify(state));
  return state;
}

/**
 * Adds models that are new on the server, and drops withdrawn ones. Models that are
 * already saved keep their data.
 *
 * The server lists models in a fixed order, so one that is added or withdrawn moves
 * every row after it, and the last page changes. Reading the ids on that page is one
 * call. Only when it changed are earlier pages read, back to the first that did not move.
 */
export async function checkForNewModels(client: McpClient, store: Store, state: State, now = Date.now()): Promise<void> {
  const models = state.models;
  const dataset = DATASETS.find(({ id }) => id === "models")!;
  const source = sourceFor(dataset, models?.tier ?? "free")!;
  const raw = await store.get(snapshotKey(dataset.id));
  // Without data, or with a full read coming up, there is nothing to compare with.
  if (!models || !raw || models.attemptedAt === DUE_NOW) return;
  const snapshot = JSON.parse(raw) as Snapshot;
  const known = snapshot.data as Row[];
  const position = new Map(known.map((row, i) => [row.id, i]));
  let pageSize = models.pageSize ?? 0;

  const pages = new Map<number, Row[]>();
  const readIds = async (page: number) => {
    const { envelope, rows } = await fetchPage(client, dataset, { ...source, groups: [[]] }, page);
    const pagination = envelope.pagination as { page_size?: number; has_more?: boolean } | undefined;
    pageSize = pagination?.page_size ?? pageSize;
    pages.set(page, rows);
    return { envelope, hasMore: pagination?.has_more === true };
  };
  /** Whether a page starts with the same model as before. */
  const isInPlace = (page: number) => {
    const row = pages.get(page)!.find(({ id }) => position.has(id));
    return row !== undefined && position.get(row.id) === (page - 1) * pageSize;
  };

  try {
    let first = pageSize ? Math.max(1, Math.ceil(known.length / pageSize)) : 1;
    let last = first;
    let { envelope, hasMore } = await readIds(first);
    const tier = parseTier(envelope.tier);
    const version = envelope.intelligence_index_version;
    if ((tier && tier !== models.tier) || (version != null && String(version) !== snapshot.version)) {
      // Another plan has other fields, and another index version has other scores.
      models.attemptedAt = DUE_NOW;
      return;
    }
    while (hasMore && last < MAX_PAGES) ({ hasMore } = await readIds(++last));
    while (first > 1 && !isInPlace(first)) await readIds(--first);

    const start = (first - 1) * pageSize;
    const data = known.slice(0, start);
    let added = 0;
    for (let page = first; page <= last; page++) {
      const ids = pages.get(page)!.map(({ id }) => id);
      const isNew = ids.some((id) => !position.has(id));
      const rows = isNew ? (await fetchPage(client, dataset, source, page)).rows : [];
      const fresh = new Map(rows.map((row) => [row.id, row]));
      for (const id of ids) {
        const at = position.get(id);
        const row = at === undefined ? (compact(fresh.get(id)) as Row | undefined) : known[at];
        if (!row) continue;
        if (at === undefined) added++;
        data.push(row);
      }
    }
    // Never replace good data with an empty list.
    if (data.length === 0) throw new McpError("upstream", `${source.tool} returned no rows`);
    if (added > 0 || data.length !== known.length) {
      await store.put(snapshotKey(dataset.id), JSON.stringify({ ...snapshot, data }));
    }
    models.pageSize = pageSize;
    models.checkedAt = new Date(now).toISOString();
  } catch (error) {
    const kind = error instanceof McpError ? error.kind : "upstream";
    console.error(`check for new models failed (${kind}): ${error instanceof Error ? error.message : error}`);
    // The plan was downgraded. A full read finds the tool that still works.
    if (kind === "plan") models.attemptedAt = DUE_NOW;
  }
}

/** The server counts calls in windows of 24 hours that start with the first call. */
interface Quota {
  startedAt: number;
  used: number;
}

/**
 * One scheduled run: reads what is due in full, or else checks for new models. Stops
 * at `dailyCalls`, and picks up again when the next window starts.
 */
export async function run(
  client: McpClient,
  store: Store,
  { refreshHours, dailyCalls }: { refreshHours: number; dailyCalls: number },
  now = Date.now(),
): Promise<void> {
  const saved = JSON.parse((await store.get(QUOTA_KEY)) ?? "null") as Quota | null;
  const quota = saved && now - saved.startedAt < 24 * HOUR ? saved : { startedAt: now, used: 0 };
  if (quota.used >= dailyCalls) return;
  client.maxCalls = dailyCalls - quota.used;
  const state = await refresh(client, store, refreshHours, now);
  // A full read of the models also finds the new ones.
  if (state.models?.attemptedAt !== new Date(now).toISOString()) {
    await checkForNewModels(client, store, state, now);
    await store.put(STATE_KEY, JSON.stringify(state));
  }
  await store.put(QUOTA_KEY, JSON.stringify({ ...quota, used: quota.used + client.calls }));
}
