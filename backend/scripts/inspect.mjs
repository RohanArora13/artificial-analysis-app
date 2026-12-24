// Prints the tools and argument schemas the real MCP server offers your key.
// Usage: AA_API_KEY=... npm run inspect. Listing tools does not use quota.
const url = process.env.MCP_URL ?? "https://mcp.artificialanalysis.ai/mcp";
const key = process.env.AA_API_KEY;
if (!key) {
  console.error("Set AA_API_KEY first.");
  process.exit(1);
}
let session;
async function send(body) {
  const response = await fetch(url, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      accept: "application/json, text/event-stream",
      "x-api-key": key,
      ...(session ? { "mcp-session-id": session } : {}),
    },
    body: JSON.stringify({ jsonrpc: "2.0", ...body }),
  });
  session = response.headers.get("mcp-session-id") ?? session;
  const text = await response.text();
  if (!response.ok) throw new Error(`HTTP ${response.status}: ${text.slice(0, 200)}`);
  const line = text.split(/\r?\n/).findLast((l) => l.startsWith("data:"));
  return text ? JSON.parse(line ? line.slice(5) : text) : null;
}
await send({
  id: 1,
  method: "initialize",
  params: { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "inspect", version: "0.1.0" } },
});
await send({ method: "notifications/initialized" });
const { result } = await send({ id: 2, method: "tools/list", params: {} });
for (const tool of result.tools) {
  console.log(`\n${tool.name}\n  ${JSON.stringify(tool.inputSchema?.properties ?? {})}`);
}
