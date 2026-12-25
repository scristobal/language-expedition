// views.mjs <folder>: the page in four shapes. Saves screenshots there and reports
// accessibility problems, sideways scrolling and errors.
import { mkdirSync, readFileSync } from "node:fs";
import { address, browser, close } from "./browser.mjs";

const out = process.argv[2] ?? "screenshots";
mkdirSync(out, { recursive: true });
let wrong = 0;
await Promise.all([[1440, 900, "light"], [1440, 900, "dark"], [768, 1000, "light"], [390, 844, "light"]].map(async ([width, height, colorScheme]) => {
  const page = await browser.newPage({ viewport: { width, height }, colorScheme }), problems = [];
  page.on("console", (m) => ["error", "warning"].includes(m.type()) && problems.push(m.text()));
  page.on("pageerror", (e) => problems.push(e.message));
  await page.goto(address, { waitUntil: "networkidle" });
  await page.screenshot({ path: `${out}/${colorScheme}-${width}.png`, fullPage: true });
  await page.evaluate(readFileSync(process.env.AXE, "utf8"));
  problems.push(...await page.evaluate(async () => [
    ...(await axe.run(document, { runOnly: ["wcag2a", "wcag2aa", "wcag21aa"] })).violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(", ")}`),
    ...(document.documentElement.scrollWidth > innerWidth ? ["it scrolls sideways"] : []),
  ]));
  wrong += problems.length;
  console.log(`${colorScheme} ${width}: ${problems.length ? problems.join("\n  ") : "fine"}`);
}));
await close();
process.exit(wrong ? 1 : 0);
