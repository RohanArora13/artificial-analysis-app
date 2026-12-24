// A stand-in for the official MCP server, for development and tests without a key.
// Every creator, model and number here is made up. Set MOCK_TIER=free to drop the
// Pro and Commercial tools.
import { createServer } from "node:http";

const PORT = Number(process.env.PORT ?? 8788);
const TIER = process.env.MOCK_TIER ?? "commercial";

const CREATORS = [
  ["Northwind", "#cc785c"], ["Halcyon", "#1f1f1f"], ["Meridian", "#34a853"], ["Bluefin", "#0668e1"],
  ["Tangerine", "#ff7000"], ["Deepwell", "#2243e6"], ["Kestrel", "#6a5fd0"], ["Sable", "#f59e1f"],
].map(([name, color], i) => ({ id: `creator-${i}`, name, color, country: "us" }));
const FAMILIES = ["Aurora", "Basalt", "Cinder", "Drift", "Ember"];

const round = (value, digits = 2) => Number(value.toFixed(digits));
/** Repeatable pseudo-random number in 0..1, so screenshots do not change between runs. */
const noise = (seed) => {
  const x = Math.sin(seed * 127.1 + 11.7) * 43758.5453;
  return x - Math.floor(x);
};

const models = CREATORS.flatMap((creator, c) =>
  FAMILIES.flatMap((family, f) =>
    ["Max", "Low"].map((effort, e) => {
      const seed = c * 50 + f * 7 + e;
      const score = Math.max(4, Math.round(66 - c * 3.4 - f * 7 - e * 6 + noise(seed) * 4));
      const input = round(0.1 + (score / 66) ** 2 * 5 * (0.5 + noise(seed + 1)));
      const index = (k) => (noise(seed + k) < 0.06 ? null : Math.max(2, Math.round(score + (noise(seed + k + 9) - 0.5) * 16)));
      const perTask = round((score / 66) ** 2 * 14 * (0.4 + noise(seed + 2)));
      return {
        id: `model-${c}-${f}-${e}`,
        name: `${creator.name} ${family} ${5 - f} (${effort})`,
        slug: `${creator.name}-${family}-${5 - f}-${effort}`.toLowerCase(),
        release_date: `2026-${String(12 - f).padStart(2, "0")}-${String(3 + c * 2).padStart(2, "0")}`,
        model_creator: creator,
        reasoning_model: e === 0,
        context_window_tokens: [1_000_000, 400_000, 200_000, 128_000, 32_000][f],
        evaluations: {
          artificial_analysis_intelligence_index: f === 4 && c === 7 ? null : score,
          artificial_analysis_coding_index: null,
          artificial_analysis_agentic_index: null,
          artificial_analysis_finance_and_accounting_index: index(3),
          artificial_analysis_strategy_and_ops_index: index(4),
          artificial_analysis_legal_index: index(5),
          artificial_analysis_healthcare_and_medical_index: index(6),
          artificial_analysis_engineering_index: index(7),
          artificial_analysis_economics_index: index(8),
          ...(TIER === "free" ? {} : {
            hle: round(noise(seed + 20) * 0.5, 3), scicode: round(0.3 + noise(seed + 21) * 0.4, 3),
            gpqa_diamond: round(0.6 + noise(seed + 22) * 0.35, 3), gdpval_aa_elo: Math.round(1100 + score * 9),
          }),
        },
        artificial_analysis_intelligence_index_cost: { total_cost: perTask * 700, cost_per_task: { total_cost: perTask } },
        pricing: {
          price_1m_input_tokens: input, price_1m_output_tokens: round(input * 4),
          price_1m_cache_hit_tokens: round(input / 10, 3), price_1m_cache_write_tokens: null,
        },
        performance_v3: {
          mean_output_tokens_per_second: Math.round(35 + noise(seed + 30) * 260),
          mean_time_to_first_token_seconds: round(0.3 + noise(seed + 31) * 3),
          mean_time_to_first_answer_token_seconds: round(4 + noise(seed + 32) * 70),
        },
      };
    }),
  ),
);

const MODALITIES = [
  "text-to-image", "image-editing", "text-to-video", "image-to-video", "text-to-video-audio", "image-to-video-audio",
  "text-to-speech", "speech-to-speech", "speech-to-text", "music/instrumental", "music/with-vocals",
];

function mediaRows(modality) {
  const m = MODALITIES.indexOf(modality);
  return Array.from({ length: 14 }, (_, i) => {
    const seed = 900 + m * 40 + i;
    const { id, name } = CREATORS[(i + m) % CREATORS.length];
    const row = { id: `${modality}-${i}`, name: `${name} ${["Prism", "Lumen", "Reel", "Echo"][m % 4]} ${9 - (i % 5)}`, model_creator: { id, name } };
    if (modality === "speech-to-text") return { ...row, aa_wer_index: round(0.031 + i * 0.006 + noise(seed) * 0.004, 3) };
    if (modality === "speech-to-speech") {
      return { ...row, bba_score: round(0.95 - i * 0.04, 2), fdb_score: i % 3 ? round(0.9 - i * 0.03, 2) : null, tau_voice_score: round(0.6 - i * 0.03, 2) };
    }
    return { ...row, elo: Math.round(1290 - i * 24 + noise(seed) * 10), ci_95: Math.round(7 + noise(seed + 5) * 14) };
  });
}

const providers = ["Cirrus", "Tessellate", "Ironbark", "Quay"].map((name, p) => ({
  id: `provider-${p}`, name, slug: name.toLowerCase(), country: "us",
  models: models.filter((_, i) => i % 7 === p).map((model, i) => ({
    id: model.id, name: model.name, slug: model.slug, endpoint_label: null, pricing: model.pricing,
    performance_v3: {
      mean_output_tokens_per_second: Math.round(60 + noise(p * 30 + i) * 400),
      mean_time_to_first_token_seconds: round(0.2 + noise(p * 31 + i) * 2),
    },
  })),
}));

const properties = {
  query: { type: "object" }, fields: { type: "array", items: { type: "string" } },
  limit_chars: { type: "integer", minimum: 512, maximum: 75000, default: 40000 },
};
const TOOLS = {
  aa_language_models_free: ["free", {}, ({ query }) => paged(models, query)],
  aa_language_models: ["pro", {}, ({ query }) => paged(models, query)],
  aa_media_rankings_free: ["free", { modality: { enum: MODALITIES } }, ({ modality }) => ({ data: mediaRows(modality) })],
  aa_language_providers: ["commercial", {}, () => ({ pagination: { has_more: false }, data: providers })],
};
const RANK = { free: 0, pro: 1, commercial: 2 };

function paged(rows, { page = 1 } = {}, size = 50) {
  return {
    intelligence_index_version: 5.1,
    pagination: { page, page_size: size, total_pages: Math.ceil(rows.length / size), has_more: page * size < rows.length },
    data: rows.slice((page - 1) * size, page * size),
  };
}

/** Keeps only the given dot paths. Arrays are walked through without an index. */
function project(value, paths) {
  if (Array.isArray(value)) return value.map((item) => project(item, paths));
  if (value === null || typeof value !== "object" || paths.some((path) => path.length === 0)) return value;
  return Object.fromEntries(
    Object.entries(value)
      .map(([key, item]) => [key, item, paths.filter((path) => path[0] === key).map((path) => path.slice(1))])
      .filter(([, , rest]) => rest.length > 0)
      .map(([key, item, rest]) => [key, project(item, rest)]),
  );
}

const text = (value) => ({ type: "text", text: value });

function reply({ method, params }) {
  if (method === "initialize") {
    return { protocolVersion: params.protocolVersion, capabilities: { tools: {} }, serverInfo: { name: "mock", version: "0" } };
  }
  if (method === "tools/list") {
    return { tools: Object.entries(TOOLS).map(([name, [, extra]]) => ({ name, inputSchema: { type: "object", properties: { ...properties, ...extra } } })) };
  }
  const tool = TOOLS[params.name];
  if (!tool || RANK[tool[0]] > RANK[TIER]) {
    return { isError: true, content: [text(`403: this tool requires a ${tool?.[0]} subscription`)] };
  }
  const { fields, limit_chars: limit = 40000, ...args } = params.arguments ?? {};
  const body = { tier: TIER, ...tool[2](args) };
  const json = JSON.stringify(fields ? project(body, fields.map((field) => field.split("."))) : body);
  const shown = json.length <= limit ? json
    : `${json.slice(0, limit - 101)}\n\n…truncated at ${limit - 101} of ${json.length} characters. Narrow the request with fields.`;
  return { content: [text(shown), text(`Artificial Analysis API usage: tier=${TIER}`)] };
}

createServer(async (request, response) => {
  let body = "";
  for await (const chunk of request) body += chunk;
  if (!request.headers["x-api-key"]) return response.writeHead(401).end("authorization required");
  const message = JSON.parse(body);
  if (message.id === undefined) return response.writeHead(202).end();
  response.writeHead(200, { "content-type": "text/event-stream", "mcp-session-id": "mock" });
  response.end(`event: message\ndata: ${JSON.stringify({ jsonrpc: "2.0", id: message.id, result: reply(message) })}\n\n`);
}).listen(PORT, () => console.log(`Mock MCP server (${TIER}) on http://localhost:${PORT}/mcp`));
