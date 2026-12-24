import { DATASETS } from "./datasets";
import { McpClient } from "./mcp";
import { readState, run, snapshotKey, SOURCE, type Store } from "./refresh";

export interface Env {
  CACHE: Store;
  AA_API_KEY?: string;
  MCP_URL: string;
  REFRESH_HOURS: string;
  DAILY_CALLS: string;
}

function json(body: unknown, status = 200, maxAge = 0): Response {
  // Snapshots are stored as JSON text, so they can be sent as they are.
  return new Response(typeof body === "string" ? body : JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": maxAge ? `public, max-age=${maxAge}` : "no-store",
      "x-content-type-options": "nosniff",
    },
  });
}

/** Serves cached snapshots only. A request can never trigger a call to the MCP server. */
export async function handle(request: Request, env: Env): Promise<Response> {
  if (request.method !== "GET") return json({ error: "method_not_allowed" }, 405);
  const path = new URL(request.url).pathname.replace(/\/+$/, "");

  if (path === "/v1/status") {
    const state = await readState(env.CACHE);
    const datasets = DATASETS.map(({ id }) => ({
      id,
      status: state[id]?.status ?? "pending",
      updatedAt: state[id]?.updatedAt ?? null,
    }));
    // Reading all models also finds the new ones, so it counts as a check.
    const { checkedAt = null, updatedAt = null } = state.models ?? {};
    const lastCheck = [checkedAt, updatedAt].filter((time) => time !== null).sort().at(-1) ?? null;
    return json({ source: SOURCE, checkedAt: lastCheck, datasets }, 200, 60);
  }

  const dataset = DATASETS.find(({ id }) => path === `/v1/${id}`);
  if (!dataset) return json({ error: "not_found" }, 404);

  const snapshot = await env.CACHE.get(snapshotKey(dataset.id));
  if (snapshot) return json(snapshot, 200, 900);

  const state = (await readState(env.CACHE))[dataset.id];
  if (state?.status === "plan") return json({ error: "not_on_plan" }, 403);
  return json({ error: "not_ready" }, 503);
}

export default {
  fetch: handle,
  async scheduled(_event: unknown, env: Env): Promise<void> {
    if (!env.AA_API_KEY) {
      console.error("AA_API_KEY is not set. Run: npx wrangler secret put AA_API_KEY");
      return;
    }
    await run(new McpClient(env.MCP_URL, env.AA_API_KEY), env.CACHE, {
      refreshHours: Number(env.REFRESH_HOURS) || 168,
      dailyCalls: Number(env.DAILY_CALLS) || 100,
    });
  },
};
