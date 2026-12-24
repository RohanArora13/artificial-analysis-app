import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import worker, { handle, type Env } from "../src/index";
import { classify, findEnvelope, McpClient, parseReply } from "../src/mcp";
import { compact, isDue, merge, readState, refresh, run, snapshotKey } from "../src/refresh";

class MemoryStore {
  readonly entries = new Map<string, string>();
  async get(key: string) {
    return this.entries.get(key) ?? null;
  }
  async put(key: string, value: string) {
    this.entries.set(key, value);
  }
}

type Handler = (args: Record<string, unknown>) => unknown;

/** An in-process MCP server. `calls` records only tool calls, the ones that use quota. */
function server(tools: Record<string, { run: Handler }>) {
  const calls: { name: string; args: Record<string, unknown> }[] = [];
  const headers: Headers[] = [];
  const fetcher = (async (_url: unknown, init: RequestInit) => {
    headers.push(new Headers(init.headers));
    const { id, method, params } = JSON.parse(init.body as string);
    if (id === undefined) return new Response(null, { status: 202 });
    let result: unknown = {};
    if (method === "tools/call") {
      calls.push({ name: params.name, args: params.arguments });
      result = tools[params.name]!.run(params.arguments);
      if (result instanceof Response) return result;
    }
    return new Response(JSON.stringify({ jsonrpc: "2.0", id, result }), {
      headers: { "content-type": "application/json", "mcp-session-id": "s1" },
    });
  }) as unknown as typeof fetch;
  return { calls, headers, client: () => new McpClient("https://mcp.test/mcp", "secret-key", fetcher) };
}

const ok = (body: object) => ({ structuredContent: body, content: [] });
const refused = { isError: true, content: [{ type: "text", text: "403: requires a Pro subscription" }] };
const row = (name: string) => ({ id: name, name });
const cut = { content: [{ type: "text", text: '{"data":[{"id":"a"\n\n…truncated at 74899 of 227788 characters. Narrow the request with fields.' }] };
const media = { run: () => ok({ tier: "free", data: [row("m")] }) };
const pageOf = (args: Record<string, unknown>) => (args.query as { page: number } | undefined)?.page ?? 1;
const saved = (store: MemoryStore, id = "models") => JSON.parse(store.entries.get(snapshotKey(id))!);
const NOW = Date.parse("2026-12-23T12:00:00Z");
const HOUR = 3_600_000;

beforeEach(() => void vi.spyOn(console, "error").mockImplementation(() => {}));
afterEach(() => void vi.restoreAllMocks());

describe("MCP client", () => {
  it("reads replies from JSON and from event streams", () => {
    const message = JSON.stringify({ jsonrpc: "2.0", id: 7, result: { a: 1 } });
    expect(parseReply("application/json", message, 7).result).toEqual({ a: 1 });
    const stream = `: ping\n\nevent: message\ndata: {"jsonrpc":"2.0","method":"note"}\n\ndata: ${message}\n\n`;
    expect(parseReply("text/event-stream", stream, 7).result).toEqual({ a: 1 });
  });

  it("finds the data list in structured, text and nested results", () => {
    const body = { tier: "free", data: [row("a")] };
    expect(findEnvelope({ structuredContent: body })).toEqual(body);
    expect(findEnvelope({ content: [{ type: "text", text: "Here you go" }, { type: "text", text: JSON.stringify(body) }] })).toEqual(body);
    expect(findEnvelope({ structuredContent: { status: 200, body } })).toEqual(body);
    expect(() => findEnvelope({ content: [{ type: "text", text: "no data" }] })).toThrow("no data list");
    expect(() => findEnvelope(cut)).toThrow("cut off");
  });

  it("sorts failures by what to do about them", () => {
    expect(classify(401, "")).toBe("auth");
    expect(classify(429, "")).toBe("rate_limit");
    expect(classify(0, "403: requires a Pro subscription")).toBe("plan");
    expect(classify(500, "oops")).toBe("upstream");
  });

  it("sends the key and keeps the session", async () => {
    const mcp = server({ t: { run: () => ok({ data: [] }) } });
    await mcp.client().call("t", {});
    expect(mcp.headers[0]!.get("x-api-key")).toBe("secret-key");
    expect(mcp.headers[2]!.get("mcp-session-id")).toBe("s1");
  });
});

describe("rows", () => {
  it("joins fields from separate calls, also inside lists", () => {
    expect(merge({ id: 1, e: { a: 1 }, m: [{ x: 1 }] }, { id: 1, e: { b: 2 }, m: [{ y: 2 }] })).toEqual({
      id: 1, e: { a: 1, b: 2 }, m: [{ x: 1, y: 2 }],
    });
    expect(() => merge([1], [1, 2])).toThrow("changed");
  });
  it("drops nulls but keeps zeros", () => {
    expect(compact([{ id: "a", e: { x: null }, p: { free: 0, y: null } }])).toEqual([{ id: "a", p: { free: 0 } }]);
  });
});

describe("refresh", () => {
  const free = (run: Handler) => ({ aa_language_models_free: { run }, aa_media_rankings_free: media });

  it("joins every page and every group of fields", async () => {
    const mcp = server(
      free((args) =>
        ok({
          tier: "free", intelligence_index_version: 5.1, pagination: { has_more: pageOf(args) < 3 },
          data: [{ id: pageOf(args), ...((args.fields as string[]).includes("data.name") ? { name: `p${pageOf(args)}` } : { pricing: { in: 1 } }) }],
        }),
      ),
    );
    const store = new MemoryStore();
    const state = await refresh(mcp.client(), store, 12, NOW);
    expect(saved(store).data).toEqual([1, 2, 3].map((n) => ({ id: n, name: `p${n}`, pricing: { in: 1 } })));
    expect(saved(store)).toMatchObject({ tier: "free", version: "5.1", updatedAt: "2026-12-23T12:00:00.000Z" });
    expect(state["media/music-instrumental"]!.status).toBe("ok");
    expect(mcp.calls.map((call) => call.args.modality)).toContain("music/instrumental");
    expect(state.providers!.status).toBe("plan");
  });

  it("asks for fewer fields when a reply is cut off", async () => {
    const mcp = server(free((args) => ((args.fields as string[]).length > 6 ? cut : ok({ tier: "free", data: [row("a")] }))));
    const store = new MemoryStore();
    expect((await refresh(mcp.client(), store, 12, NOW)).models!.status).toBe("ok");
    const asked = mcp.calls.flatMap((call) => (call.args.fields as string[] | undefined) ?? []);
    expect(asked).toContain("data.evaluations.artificial_analysis_economics_index");
  });

  it("follows the key to a better plan and back, without calls the plan refuses", async () => {
    let tier = "free";
    const mcp = server({
      ...free(() => ok({ tier, data: [row("free")] })),
      aa_language_models: { run: () => (tier === "free" ? refused : ok({ tier, data: [row("pro")] })) },
    });
    const store = new MemoryStore();
    const next = async (hours: number) => {
      await refresh(mcp.client(), store, 12, NOW + hours * HOUR);
      return saved(store).data[0].name;
    };
    expect(await next(0)).toBe("free");
    expect(mcp.calls.some((call) => call.name === "aa_language_models")).toBe(false);
    tier = "pro";
    expect(await next(12)).toBe("pro");
    tier = "free";
    expect(await next(24)).toBe("free");
  });

  it("stays inside the free plan's 100 calls a day, even while models keep failing", async () => {
    for (const lastPage of [ok({ tier: "free", data: [row("a")] }), new Response("down", { status: 500 })]) {
      const more = ok({ tier: "free", pagination: { has_more: true }, data: [row("a")] });
      const mcp = server(free((args) => (pageOf(args) < 5 ? more : lastPage instanceof Response ? lastPage.clone() : lastPage)));
      const store = new MemoryStore();
      for (let i = 0; i < 96; i++) await run(mcp.client(), store, { refreshHours: 168, dailyCalls: 100 }, NOW + i * HOUR * 0.25);
      expect(mcp.calls.length).toBeLessThanOrEqual(100);
    }
  });

  it("keeps the last good data when a refresh fails or comes back empty", async () => {
    let result: unknown = ok({ data: [row("good")] });
    const mcp = server({ aa_language_models_free: { run: () => result }, aa_media_rankings_free: media });
    const store = new MemoryStore();
    await refresh(mcp.client(), store, 6, NOW);
    for (const bad of [ok({ data: [] }), new Response("down", { status: 500 })]) {
      result = bad;
      await refresh(mcp.client(), store, 6, NOW + 7 * HOUR);
      expect(saved(store).data).toEqual([row("good")]);
      expect((await readState(store)).models).toMatchObject({ updatedAt: "2026-12-23T12:00:00.000Z" });
    }
  });

  it("stops at once when the key is bad or the quota is gone", async () => {
    for (const status of [401, 429]) {
      const mcp = server({ aa_language_models_free: { run: () => new Response("", { status }) }, aa_media_rankings_free: media });
      await refresh(mcp.client(), new MemoryStore(), 6, NOW);
      expect(mcp.calls).toHaveLength(1);
    }
  });

  it("recovers on the next run once a bad key is replaced", async () => {
    let result: unknown = new Response("", { status: 401 });
    const mcp = server({ aa_language_models_free: { run: () => result }, aa_media_rankings_free: media });
    const store = new MemoryStore();
    await refresh(mcp.client(), store, 6, NOW);
    result = ok({ data: [row("a")] });
    expect((await refresh(mcp.client(), store, 6, NOW + HOUR / 2)).models!.status).toBe("ok");
  });

  it("knows when a dataset is due", () => {
    const at = (status: "ok" | "plan" | "error", hours: number) =>
      isDue({ status, updatedAt: null, attemptedAt: new Date(NOW - hours * HOUR).toISOString() }, NOW, 6);
    expect(isDue(undefined, NOW, 6)).toBe(true);
    expect([at("ok", 5), at("ok", 6), at("error", 2), at("error", 3), at("plan", 23), at("plan", 24)]).toEqual([
      false, true, false, true, false, true,
    ]);
  });
});

describe("check for new models", () => {
  const PAGE = 10;
  const QUARTER = HOUR / 4;
  const settings = { refreshHours: 168, dailyCalls: 100 };

  /** A server that lists `ids` in order, ten to a page. `score` stands for data that changes. */
  function setup(count: number) {
    const list = { ids: Array.from({ length: count }, (_, i) => i * 10), score: 1, version: 5.1, down: false };
    const mcp = server({
      aa_language_models_free: {
        run: (args) => {
          if (list.down) return new Response("down", { status: 500 });
          const page = pageOf(args);
          const wantsData = (args.fields as string[]).includes("data.name");
          return ok({
            tier: "free", intelligence_index_version: list.version,
            pagination: { page, page_size: PAGE, has_more: page * PAGE < list.ids.length },
            data: list.ids.slice((page - 1) * PAGE, page * PAGE).map((id) => ({ id, ...(wantsData && { score: list.score }) })),
          });
        },
      },
      aa_media_rankings_free: media,
    });
    const store = new MemoryStore();
    let runs = 0;
    /** Runs the schedule once, 15 minutes after the last time, and counts the calls. */
    const tick = async () => {
      const before = mcp.calls.length;
      await run(mcp.client(), store, settings, NOW + runs++ * QUARTER);
      return mcp.calls.length - before;
    };
    const add = (...ids: number[]) => (list.ids = [...list.ids, ...ids].sort((a, b) => a - b));
    const ids = () => saved(store).data.map(({ id }: { id: number }) => id);
    const checkedAt = async () => (await readState(store)).models!.checkedAt;
    return { list, mcp, store, tick, add, ids, checkedAt };
  }

  it("takes one call when nothing is new", async () => {
    const { tick, checkedAt } = setup(45);
    await tick();
    await tick(); // Learns the page size.
    expect([await tick(), await tick()]).toEqual([1, 1]);
    expect(await checkedAt()).toBe("2026-12-23T12:45:00.000Z");
  });

  it("finds new models on any page and leaves saved ones alone", async () => {
    // 50 fills the last page, so one more starts a new page.
    for (const count of [45, 50]) {
      for (const added of [[5], [255], [9999], [5, 6, 255], Array.from({ length: 12 }, (_, i) => 101 + i * 10)]) {
        const { list, tick, add, ids, store } = setup(count);
        await tick();
        await tick();
        list.score = 2;
        add(...added);
        await tick();
        expect(ids()).toEqual(list.ids);
        for (const { id, score } of saved(store).data) expect(score).toBe(added.includes(id) ? 2 : 1);
        expect(saved(store).updatedAt).toBe("2026-12-23T12:00:00.000Z");
        expect(await tick()).toBe(1);
      }
    }
  });

  it("drops withdrawn models, also when the last page disappears", async () => {
    for (const count of [45, 41]) {
      const { list, tick, ids } = setup(count);
      await tick();
      await tick();
      list.ids = list.ids.filter((id) => id !== 120);
      await tick();
      expect(ids()).toEqual(list.ids);
      expect(await tick()).toBe(1);
    }
  });

  it("does not count a failed check, and catches up on the next one", async () => {
    const { list, tick, add, ids, checkedAt } = setup(45);
    await tick();
    await tick();
    list.down = true;
    add(5);
    await tick();
    expect(await checkedAt()).toBe("2026-12-23T12:15:00.000Z");
    list.down = false;
    await tick();
    expect(ids()).toEqual(list.ids);
    expect(await checkedAt()).toBe("2026-12-23T12:45:00.000Z");
  });

  it("reads everything again when the index version changes", async () => {
    const { list, tick, store } = setup(45);
    await tick();
    await tick();
    Object.assign(list, { version: 6, score: 2 });
    await tick();
    await tick();
    expect(saved(store)).toMatchObject({ version: "6" });
    expect(saved(store).data.every(({ score }: { score: number }) => score === 2)).toBe(true);
  });

  it("stops at the daily limit and resumes in the next window", async () => {
    const { mcp, tick, checkedAt } = setup(45);
    for (let i = 0; i < 96; i++) await tick();
    expect(mcp.calls).toHaveLength(100);
    expect(await tick()).toBe(1);
    expect(await checkedAt()).toBe("2026-12-24T12:00:00.000Z");
  });
});

describe("public API", () => {
  const env = (store: MemoryStore): Env => ({ CACHE: store, AA_API_KEY: "secret-key", MCP_URL: "https://mcp.test", REFRESH_HOURS: "6", DAILY_CALLS: "100" });
  const get = (path: string, store = new MemoryStore(), method = "GET") =>
    handle(new Request(`https://app.test${path}`, { method }), env(store));

  it("serves a cached snapshot with attribution", async () => {
    const mcp = server({ aa_language_models_free: { run: () => ok({ tier: "free", data: [row("a")] }) }, aa_media_rankings_free: media });
    const store = new MemoryStore();
    await refresh(mcp.client(), store, 6, NOW);
    const response = await get("/v1/models", store);
    expect(response.headers.get("cache-control")).toBe("public, max-age=900");
    expect(await response.json()).toMatchObject({ source: { name: "Artificial Analysis" }, data: [row("a")] });
    expect((await get("/v1/media/text-to-image", store)).status).toBe(200);
    expect((await get("/v1/providers", store)).status).toBe(403);
  });

  it("says when it last checked for new models", async () => {
    const mcp = server({ aa_language_models_free: { run: () => ok({ tier: "free", data: [row("a")] }) }, aa_media_rankings_free: media });
    const store = new MemoryStore();
    const checkedAt = async () => ((await (await get("/v1/status", store)).json()) as { checkedAt: string | null }).checkedAt;
    expect(await checkedAt()).toBeNull();
    for (const [minutes, expected] of [[0, "2026-12-23T12:00:00.000Z"], [15, "2026-12-23T12:15:00.000Z"]] as const) {
      await run(mcp.client(), store, { refreshHours: 168, dailyCalls: 100 }, NOW + minutes * 60_000);
      expect(await checkedAt()).toBe(expected);
    }
  });

  it("never calls the MCP server for a visitor", async () => {
    const spy = vi.spyOn(globalThis, "fetch");
    expect((await get("/v1/models")).status).toBe(503);
    expect((await get("/v1/status")).status).toBe(200);
    expect(spy).not.toHaveBeenCalled();
  });

  it("rejects unknown paths and other methods", async () => {
    expect((await get("/v1/state")).status).toBe(404);
    expect((await get("/v1/models", undefined, "POST")).status).toBe(405);
  });

  it("does nothing on schedule without a key", async () => {
    const store = new MemoryStore();
    await worker.scheduled(null, { ...env(store), AA_API_KEY: undefined });
    expect(store.entries.size).toBe(0);
  });
});
