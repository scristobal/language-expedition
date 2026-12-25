// Keeps Pyright loaded, like Warm.java does for compilers on the JVM.
//   node pyright.js <folder of the pyright package>
const fs = require("fs"), at = process.argv[2];
global.__rootDirectory = at + "/dist/";
class Exit { constructor(code) { this.code = code; } }
const answers = fs.openSync("/dev/fd/1", "w"), write = [process.stdout, process.stderr];
let says = null, finish = null;
for (const stream of write) stream.write = (text, encoding, done) => { if (says !== null) says += text; (typeof encoding === "function" ? encoding : done)?.(); return true; };
process.exit = (code) => { finish?.(code ?? 0); throw new Exit(code); };
process.on("uncaughtException", (e) => { if (!(e instanceof Exit)) { says += e.stack; finish?.(3); } });
process.on("unhandledRejection", (e) => { if (!(e instanceof Exit)) { says += e?.stack; finish?.(3); } });
const run = (file) => new Promise((resolve) => {
  says = "";
  const before = new Set(process.eventNames().flatMap((e) => process.listeners(e)));
  finish = (code) => {
    finish = null;
    // Pyright expects to run once, so it leaves its listeners behind.
    for (const e of process.eventNames()) for (const l of process.listeners(e)) if (!before.has(l)) process.removeListener(e, l);
    fs.writeFileSync(process.env.SAYS ?? "/tmp/says", says);
    says = null;
    resolve(code);
  };
  process.argv = [process.argv[0], at + "/index.js", file];
  // Every run needs a fresh program: it remembers which files it has seen.
  delete require.cache[require.resolve(at + "/dist/pyright")];
  // The command ends by setting an exit code and running out of things to do.
  process.exitCode = undefined;
  const ended = setInterval(() => { if (process.exitCode !== undefined || !finish) { clearInterval(ended); finish?.(process.exitCode); } }, 5);
  try { require(at + "/dist/pyright"); } catch (e) { if (!(e instanceof Exit)) throw e; }
});
let queue = Promise.resolve();
require("readline").createInterface({ input: process.stdin }).on("line", (file) => { queue = queue.then(() => run(file)).then((code) => fs.writeSync(answers, code + "\n")); });
