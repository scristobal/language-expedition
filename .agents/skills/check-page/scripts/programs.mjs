// programs.mjs [--times] [language ...]: runs the page's programs and its suggested
// changes in Chromium, all of them or only those languages (names as in the address).
// --times does one language at a time and says which `takes` to write in languages.json.
import { address, browser, close } from "./browser.mjs";

const times = process.argv.includes("--times"), only = process.argv.slice(2).filter((a) => a !== "--times");
const start = await browser.newPage();
await start.goto(address);
const languages = (await start.evaluate(() => LANGUAGES.map(({ id, slug, more, programs, takes }) => ({ id, slug, change: more.try, takes, programs: programs.map((p) => p.name) }))))
  .filter((l) => !only.length || only.includes(l.slug));
await start.close();
const unknown = only.filter((o) => !languages.some((l) => l.slug === o));
if (unknown.length) { console.log(`There is no ${unknown.join(", ")}.`); await close(); process.exit(1); }

let wrong = 0, ran = 0;
async function check(l) {
  const page = await browser.newPage(), took = [];
  // Presses a button, waits for the end, and compares it with what the page promises.
  const press = async (button, name, expect) => {
    const from = performance.now();
    await page.click(button);
    await page.waitForFunction(() => !now.job, null, { timeout: 400_000, polling: 50 });
    const r = await page.evaluate(() => ({ trouble: now.trouble, end: now.shown?.end, recorded: now.shown?.recorded, prints: now.shown?.prints }));
    const promised = await page.evaluate((name) => now.lang.programs.find((p) => p.name === name)?.prints.trimEnd(), name);
    const good = !r.trouble && !r.recorded && (expect === undefined ? r.end === "done" && r.prints === promised
      : ["refused", "crash"].includes(expect) ? r.end === expect : r.end === "done" && r.prints.includes(expect));
    took.push((performance.now() - from) / 1000);
    ran++; wrong += !good;
    if (!good) console.log(`WRONG ${l.slug} ${name}: ${r.trouble ?? r.end}\n--- expected ${expect ?? promised}\n--- got\n${r.prints}`);
  };
  try {
    // The shopping list was compiled before the machine was saved, so it can't be the first.
    await page.goto(`${address}#/${l.slug}/more`);
    await page.waitForFunction(() => Machines.known());
    await press("#run", "more");
    await press("#idea button", "changed", l.change.then);
    for (const name of l.programs.filter((n) => n !== "more")) {
      await page.goto(`${address}#/${l.slug}/${name}`);
      await page.waitForFunction((n) => now.name === n, name);
      await press("#run", name);
    }
  } catch (e) { wrong++; console.log(`WRONG ${l.slug}: ${e.message}`); }
  await page.close();
  const next = took.slice(1).sort((a, b) => a - b)[Math.floor((took.length - 1) / 2)];
  console.log(`${l.slug}: ${took.map((s) => s.toFixed(1)).join(", ")} s${times ? `   "takes": [${Math.round(took[0])}, ${Math.round(next)}], now ${JSON.stringify(l.takes)}` : ""}`);
}
// The slow ones first, so that none is left alone at the end.
const queue = times ? languages : languages.sort((a, b) => b.takes[0] + 3 * b.takes[1] - a.takes[0] - 3 * a.takes[1]);
await Promise.all(Array.from({ length: times ? 1 : 5 }, async () => { while (queue.length) await check(queue.shift()); }));
await close();
console.log(wrong ? `${wrong} wrong` : `All ${ran} went as the page says.`);
process.exit(wrong ? 1 : 0);
