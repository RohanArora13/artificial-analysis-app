/** Minimal MCP client (Streamable HTTP) for the official Artificial Analysis server. */

/** `too_large`: the reply was cut off, so ask for fewer fields. */
export type McpErrorKind = "auth" | "plan" | "rate_limit" | "too_large" | "upstream";

export class McpError extends Error {
  constructor(
    readonly kind: McpErrorKind,
    message: string,
  ) {
    super(message);
    this.name = "McpError";
  }
}

const PROTOCOL_VERSION = "2025-06-18";
const TIMEOUT_MS = 30_000;

type Json = Record<string, unknown>;

function isObject(value: unknown): value is Json {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** Maps the text of a failed call to something the refresh job can act on. */
export function classify(status: number, text: string): McpErrorKind {
  if (status === 401 || /\b401\b|invalid[_ ]token|invalid api key/i.test(text)) return "auth";
  if (status === 429 || /\b429\b|rate limit/i.test(text)) return "rate_limit";
  if (status === 403 || /\b403\b|subscription|requires? (a )?(pro|commercial)/i.test(text)) return "plan";
  return "upstream";
}

/** Reads a JSON-RPC reply from a plain JSON body or from a server-sent event stream. */
export function parseReply(contentType: string, body: string, id: number): Json {
  const messages: unknown[] = [];
  if (contentType.includes("text/event-stream")) {
    for (const event of body.split(/\r?\n\r?\n/)) {
      const data = event
        .split(/\r?\n/)
        .filter((line) => line.startsWith("data:"))
        .map((line) => line.slice(5).trimStart())
        .join("\n");
      if (data) messages.push(JSON.parse(data));
    }
  } else {
    messages.push(JSON.parse(body));
  }
  const reply = messages.flat().find((m) => isObject(m) && m.id === id);
  if (!isObject(reply)) throw new McpError("upstream", "No reply to the request");
  return reply;
}

/** Finds the API envelope (`{ data: [...] }`) in a tool result, however it is wrapped. */
export function findEnvelope(result: Json): Json {
  const candidates: unknown[] = [result.structuredContent];
  const texts: string[] = [];
  for (const item of Array.isArray(result.content) ? result.content : []) {
    if (!isObject(item) || typeof item.text !== "string") continue;
    texts.push(item.text);
    try {
      candidates.push(JSON.parse(item.text));
    } catch {
      // Prose alongside the data. Skip it.
    }
  }
  const search = (value: unknown, depth: number): Json | undefined => {
    if (!isObject(value) || depth > 3) return undefined;
    if (Array.isArray(value.data)) return value;
    for (const child of Object.values(value)) {
      const found = search(child, depth + 1);
      if (found) return found;
    }
    return undefined;
  };
  for (const candidate of candidates) {
    const found = search(candidate, 0);
    if (found) return found;
  }
  if (texts.some((text) => /truncated at \d+ of \d+ characters/.test(text.slice(-300)))) {
    throw new McpError("too_large", "The reply was cut off");
  }
  throw new McpError("upstream", `Tool result has no data list: ${texts.join(" ").slice(0, 160)}`);
}

export class McpClient {
  /** Tool calls made so far. Only these use quota. */
  calls = 0;
  private nextId = 1;
  private sessionId: string | null = null;
  private connected: Promise<void> | null = null;

  constructor(
    private readonly url: string,
    private readonly apiKey: string,
    private readonly fetcher: typeof fetch = (input, init) => fetch(input, init),
    /** Calls past this many fail here, without reaching the server. */
    public maxCalls = Infinity,
  ) {}

  private async post(payload: Json): Promise<Response> {
    const headers: Record<string, string> = {
      "content-type": "application/json",
      accept: "application/json, text/event-stream",
      "x-api-key": this.apiKey,
      "mcp-protocol-version": PROTOCOL_VERSION,
    };
    if (this.sessionId) headers["mcp-session-id"] = this.sessionId;
    return this.fetcher(this.url, {
      method: "POST",
      headers,
      body: JSON.stringify({ jsonrpc: "2.0", ...payload }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
  }

  private async request(method: string, params: Json): Promise<Json> {
    const id = this.nextId++;
    const response = await this.post({ id, method, params });
    const body = await response.text();
    if (!response.ok) {
      throw new McpError(classify(response.status, body), `${method}: HTTP ${response.status}`);
    }
    this.sessionId = response.headers.get("mcp-session-id") ?? this.sessionId;
    const reply = parseReply(response.headers.get("content-type") ?? "", body, id);
    if (isObject(reply.error)) {
      const message = String(reply.error.message ?? "unknown error");
      throw new McpError(classify(0, message), `${method}: ${message}`);
    }
    return isObject(reply.result) ? reply.result : {};
  }

  private connect(): Promise<void> {
    this.connected ??= (async () => {
      await this.request("initialize", {
        protocolVersion: PROTOCOL_VERSION,
        capabilities: {},
        clientInfo: { name: "artificial-analysis-app", version: "0.1.0" },
      });
      await (await this.post({ method: "notifications/initialized" })).text();
    })();
    return this.connected;
  }

  async call(name: string, args: Json): Promise<Json> {
    if (this.calls >= this.maxCalls) throw new McpError("rate_limit", "Today's call budget is used up");
    await this.connect();
    this.calls++;
    const result = await this.request("tools/call", { name, arguments: args });
    if (result.isError) {
      const text = JSON.stringify(result.content ?? "");
      throw new McpError(classify(0, text), `${name}: ${text.slice(0, 200)}`);
    }
    return findEnvelope(result);
  }
}
