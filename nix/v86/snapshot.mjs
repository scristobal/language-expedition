// Boots a machine in wasm, checks and runs the page's programs in it the way the
// page does, compares the results, and saves the machine with its compilers still warm in memory.
// usage: node snapshot.mjs <config.json> <out-file>
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
const [config, out] = process.argv.slice(2);
const c = JSON.parse(readFileSync(config, "utf8"));
const { V86 } = await import(join(c.v86, "libv86.mjs"));
const load = (p) => { const b = readFileSync(p); return { buffer: b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) }; };

const machine = new V86({
  wasm_path: join(c.v86, "v86.wasm"), bios: load(join(c.v86, "seabios.bin")), vga_bios: load(join(c.v86, "vgabios.bin")),
  bzimage: load(c.kernel), cmdline: c.cmdline, memory_size: c.memory * 2 ** 20, vga_memory_size: 2 ** 21,
  filesystem: { basefs: join(c.root, "fs.json"), baseurl: join(c.root, "files/") },
  disable_keyboard: true, disable_mouse: true, disable_speaker: true, autostart: true,
});
let line = "", prints = [], heard = () => {};
const recent = [], text = (base64 = "") => Buffer.from(base64, "base64");
machine.add_listener("serial0-output-byte", (b) => {
  if (b !== 10) { line += String.fromCharCode(b); return; }
  const l = line.trim(); line = "";
  recent.push(l.slice(0, 300)); if (recent.length > 40) recent.shift();
  if (l.startsWith("OUT ")) prints.push(text(l.slice(4)));
  heard(l);
});
const wait = (word, seconds) => new Promise((ok, no) => {
  const t = setTimeout(() => no(new Error(`no ${word} after ${seconds} s. Last lines:\n${recent.join("\n")}`)), seconds * 1000);
  heard = (l) => { if (l.startsWith(word)) { clearTimeout(t); ok(l); } };
});
const ask = async (request, file, code) => {
  prints = [];
  const answer = wait("DONE", 120);
  machine.serial0_send(`${request} ${file} ${Buffer.from(code.trimEnd() + "\n").toString("base64")}\n`);
  return (await answer).split(" ").slice(1);
};
const tidy = (b) => b.toString().replaceAll("/tmp/job/", "").trimEnd();

// How a program ends, and what the page would show. See run() in site/app.js.
async function run(l, { code }) {
  if (l.check) {
    const [exit, says] = await ask(l.tool, l.file, code);
    if (exit !== "0") return { end: "refused", prints: tidy(text(says)) };
  }
  const [exit, why, says] = await ask("go:" + l.tool, l.file, code);
  if (why === "build") return { end: "refused", prints: tidy(text(says)) };
  const printed = tidy(Buffer.concat(prints));
  return { end: exit === "0" ? "done" : l.refuses && new RegExp(l.refuses, "m").test(printed) ? "refused" : "crash", prints: printed };
}
const right = (r, { expect, prints }) => (expect === undefined ? r.end === "done" && r.prints === prints.trimEnd()
  : ["refused", "crash"].includes(expect) ? r.end === expect : r.end === "done" && r.prints.includes(expect));

const seconds = (t) => ((performance.now() - t) / 1000).toFixed(1);
let t = performance.now(), wrong = 0;
await wait("READY", 60);
console.log(`booted in ${seconds(t)} s`);
// These load parts of the standard library that people are likely to use.
for (const { tool, file, code } of c.warm) {
  const [exit, why, says] = await ask("go:" + tool, file, code);
  if (exit !== "0") { wrong++; console.log(`${file}: WRONG, ${exit} ${why}\n${text(says)}${Buffer.concat(prints)}`); }
}
// The page only checks a program if it has no main function.
for (const l of c.languages) {
  const { name, code } = l.cases.at(-1), [exit, says] = await ask(l.tool, l.file, code);
  if (exit !== "0") { wrong++; console.log(`${l.tool} ${name}: WRONG, the check should accept it\n${text(says)}`); }
}
// Twice, so that everything they read is in memory.
for (const _ of [1, 2]) for (const l of c.languages) for (const p of l.cases) {
  t = performance.now();
  const r = await run(l, p), good = right(r, p);
  wrong += !good;
  console.log(`${l.tool} ${p.name}: ${r.end} in ${seconds(t)} s${good ? "" : `  WRONG, expected ${p.expect ?? p.prints}\nbut got:\n${r.prints.slice(0, 1500)}`}`);
}
if (wrong) process.exit(1);
await new Promise((r) => setTimeout(r, 500));
const state = Buffer.from(await machine.save_state());
writeFileSync(out, state);
console.log(`state: ${(state.length / 1e6).toFixed(0)} MB`);
process.exit(0);
