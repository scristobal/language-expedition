"use strict";
/* One small Linux computer in WebAssembly, with one compiler on it. It starts
   from a saved state, so there's no waiting for it to boot.
   See nix/v86 for how it's made. */
importScripts("./machine/libv86.js");

const AT = "./machine/";
let machine, line = "", answer = null;
const queue = [];

onmessage = ({ data }) => {
  if (data.stop) return answer && machine.serial0_send("stop\n");
  if (data.start) return start(data.start);
  queue.push(data);
  next();
};

function start({ id, memory, cmdline, bytes }) {
  machine = new V86({
    wasm_path: AT + "v86.wasm",
    bios: { url: AT + "seabios.bin" },
    vga_bios: { url: AT + "vgabios.bin" },
    bzimage: { url: AT + "bzImage" },
    cmdline,
    memory_size: memory * 2 ** 20,
    vga_memory_size: 2 ** 21,
    filesystem: { basefs: `${AT}${id}/fs.json`, baseurl: AT + "files/" },
    initial_state: { url: `${AT}${id}/state.zst` },
    disable_keyboard: true, disable_mouse: true, disable_speaker: true,
    autostart: true,
  });
  machine.add_listener("download-progress", (e) => {
    if (e.file_name.endsWith("state.zst")) postMessage({ loaded: e.loaded, total: bytes });
  });
  machine.add_listener("download-error", (e) => postMessage({ broken: `Couldn't load ${e.file_name}.` }));
  machine.add_listener("serial0-output-byte", (b) => {
    if (b !== 10) { line += String.fromCharCode(b); return; }
    const words = line.trim().split(" ");
    line = "";
    if (answer) hear(words);
  });
  machine.add_listener("emulator-started", () => { machine.ready = true; postMessage({ ready: true }); next(); });
}

// The machine answers DONE at the end. If it's running a program and not only
// checking it, RUN and OUT come before that. See nix/qemu/init.
function hear([word, code, more = "", messages = ""]) {
  const { job, go, at, text } = answer;
  if (word === "RUN") { answer.at = performance.now(); postMessage({ job, note: { going: true } }); }
  if (word === "OUT") postMessage({ job, note: { going: true, prints: text.decode(bytes(code), { stream: true }) } });
  if (word !== "DONE") return;
  const ms = performance.now() - at;
  answer = null;
  if (!go) postMessage({ job, done: { ok: code === "0", ms, says: decode(more) } });
  else postMessage({ job, done: { code: +code, why: more, ms, says: decode(messages) } });
  next();
}

// The machine's shell reads one line at a time: a compiler, a file name and
// the code.
function next() {
  if (!machine?.ready || answer || !queue.length) return;
  const { job, go, tool, file, code } = queue.shift();
  answer = { job, go, at: performance.now(), text: new TextDecoder() };
  machine.serial0_send(`${go ? "go:" : ""}${tool} ${file} ${encode(code)}\n`);
}

const encode = (text) => btoa(Array.from(new TextEncoder().encode(text), (b) => String.fromCharCode(b)).join(""));
const bytes = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));
const decode = (text) => new TextDecoder().decode(bytes(text));
