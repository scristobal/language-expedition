// Serves the built page and opens Chromium. `nix run .#with-browser` sets the variables.
import { spawn } from "node:child_process";
import { createRequire } from "node:module";
import { createServer } from "node:net";

const { chromium } = createRequire(import.meta.url)(process.env.PLAYWRIGHT);
const port = await new Promise((ok) => { const s = createServer().listen(0, "127.0.0.1", () => { const { port } = s.address(); s.close(() => ok(port)); }); });
const server = spawn("python3", [process.env.SERVE, process.env.SITE, port], { stdio: "inherit" });
export const address = `http://localhost:${port}/`;
for (let i = 0; ; i++) {
  try { await fetch(address); break; } catch (e) { if (i === 50) throw e; await new Promise((r) => setTimeout(r, 100)); }
}
export const browser = await chromium.launch();
export const close = async () => { await browser.close(); server.kill(); };
process.on("exit", () => server.kill());
