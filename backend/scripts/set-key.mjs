// Asks for the Artificial Analysis key without showing it, and saves it to .dev.vars,
// which is git-ignored. Usage: npm run key
import { writeFileSync } from "node:fs";
import { createInterface } from "node:readline";

if (!process.stdin.isTTY) {
  console.error("Run this in a terminal.");
  process.exit(1);
}
const prompt = createInterface({ input: process.stdin, output: process.stdout, terminal: true });
prompt.question("Paste your Artificial Analysis API key (it stays hidden), then press Enter: ", (answer) => {
  prompt.close();
  const key = answer.trim();
  if (!/^aa_\S+$/.test(key)) {
    console.error("\nThat does not look like a key. Keys start with aa_. Nothing was saved.");
    process.exit(1);
  }
  const file = new URL("../.dev.vars", import.meta.url);
  writeFileSync(file, `AA_API_KEY=${key}\nMCP_URL=https://mcp.artificialanalysis.ai/mcp\n`, { mode: 0o600 });
  console.log("\nSaved to backend/.dev.vars. Restart `npm run dev` to use it.");
});
// Hide everything typed after the question.
prompt._writeToOutput = () => {};
