/* A 64-bit PC in WebAssembly, with one compiler on it: QEMU, the same program
   that runs virtual machines on servers. It continues a saved machine in which
   the compiler already did some work, so nothing has to start.
   Its disk is far too big to download, so it gets only the pieces that are read.
   See nix/qemu for how it's made. */
import startPC from "./machine/pc/qemu-system-x86_64.js";

const AT = new URL("./machine/pc/", import.meta.url).href;
const KEEP = 128; // pieces of the disk to remember, 1 MB each
let ready = false, answer = null, send, unzstd;
const queue = [];

onmessage = ({ data }) => {
  if (data.stop) return answer && send("stop\n");
  if (data.start) return start(data.start).catch((e) => postMessage({ broken: `The machine didn't start: ${e.message}` }));
  queue.push(data);
  next();
};
onunhandledrejection = (e) => postMessage({ broken: `The machine crashed: ${e.reason?.message ?? e.reason}` });

const need = async (url) => { const r = await fetch(url); if (!r.ok) throw new Error(`couldn't load ${url.slice(AT.length)}`); return r; };
const partUrl = (key) => `${AT}parts/${key}.zst`;

function unpack(packed, size) {
  const x = unzstd.exports, from = x.malloc(packed.length), to = x.malloc(size);
  new Uint8Array(x.memory.buffer).set(packed, from);
  const n = x.ZSTD_decompress(to, size, from, packed.length);
  if (x.ZSTD_isError(n)) throw new Error("a piece of the machine is damaged");
  const data = new Uint8Array(x.memory.buffer).slice(to, to + n);
  x.free(from); x.free(to);
  return data;
}

// QEMU waits for each read, so this can't be asynchronous. Workers may do that.
function fetchNow(key) {
  for (let attempt = 1; ; attempt++) {
    const r = new XMLHttpRequest();
    r.open("GET", partUrl(key), false);
    r.responseType = "arraybuffer";
    try { r.send(); if (r.status === 200) return new Uint8Array(r.response); } catch { /* try again */ }
    if (attempt === 4) { postMessage({ broken: "Couldn't load a piece of the machine's disk." }); throw new Error("disk"); }
  }
}

// A file made of pieces. `take` returns the bytes of one piece.
const file = ({ size, step, parts }, take) => ({
  size,
  read(buffer, offset, length, position) {
    while (length > 0) {
      const i = Math.floor(position / step), at = position % step, n = Math.min(length, step - at);
      if (parts[i]) buffer.set(take(i, parts[i], Math.min(step, size - i * step)).subarray(at, at + n), offset);
      else buffer.fill(0, offset, offset + n);
      offset += n; position += n; length -= n;
    }
  },
});

function disk(index) {
  const kept = new Map();
  return file(index, (i, key, size) => {
    let data = kept.get(key);
    if (data) kept.delete(key);
    else data = unpack(fetchNow(key), size);
    kept.set(key, data);
    if (kept.size > KEEP) kept.delete(kept.keys().next().value);
    return data;
  });
}

// The saved memory is read once, from start to end.
function memory(index, packed) {
  let current = -1, data;
  return file(index, (i, key, size) => {
    if (i !== current) { data = unpack(packed[i], size); packed[i] = null; current = i; }
    return data;
  });
}

async function start({ id, args }) {
  const [diskIndex, state, qboot, dma] = await Promise.all([
    need(AT + "disk.json").then((r) => r.json()), need(`${AT}${id}.json`).then((r) => r.json()),
    ...["qboot.rom", "linuxboot_dma.bin"].map((f) => need(AT + f).then((r) => r.arrayBuffer())),
    need(AT + "unzstd.wasm").then((r) => r.arrayBuffer()).then((b) => WebAssembly.instantiate(b, { env: { emscripten_notify_memory_growth() {} } })).then((r) => { unzstd = r.instance; unzstd.exports._initialize?.(); }),
  ]);
  const packed = [];
  let loaded = 0, following = 0;
  const load = async () => {
    while (following < state.parts.length) {
      const i = following++, key = state.parts[i];
      if (!key) continue;
      packed[i] = new Uint8Array(await (await need(partUrl(key))).arrayBuffer());
      loaded += packed[i].length;
      postMessage({ loaded, total: state.packed });
    }
  };
  await Promise.all(Array.from({ length: 6 }, load));

  const heard = [];
  await boot({
    files: { "qboot.rom": new Uint8Array(qboot), "linuxboot_dma.bin": new Uint8Array(dma) },
    disks: { disk: disk(diskIndex), state: memory(state, packed) },
    args: ["-L", "/", ...args, "-chardev", "pipe,id=s,path=/serial", "-serial", "chardev:s", "-incoming", "file:/state",
      "-drive", "id=d,file=/disk,format=raw,if=none,read-only=on,file.locking=off", "-device", "virtio-blk-device,drive=d"],
    online: (line) => {
      const words = line.trim().split(" ");
      if (words[0] === "AWAKE" && !ready) { ready = true; clearInterval(knocking); postMessage({ ready: true }); next(); }
      if (answer) hear(words);
    },
    log: (text) => { heard.push(text); console.debug("QEMU:", text); },
    stopped: (code) => postMessage({ broken: `The machine stopped (${code}). ${heard.slice(-2).join(" ")}` }),
  });
  // What's sent while the memory is still loading is lost, so ask until it answers.
  const knocking = setInterval(() => send("wake\n"), 200);
}

// Starts QEMU in this thread, with `disks` as files that are read on demand and
// a serial port that is a pair of devices.
async function boot({ files, disks, args, online, log, stopped }) {
  const inbox = [];
  let serial;
  await startPC({
    arguments: args,
    print: log, printErr: log, onExit: stopped, onAbort: stopped,
    preRun: [({ FS }) => {
      for (const [name, data] of Object.entries(files)) FS.writeFile("/" + name, data, { canOwn: true });
      for (const [name, disk] of Object.entries(disks)) {
        const node = FS.createFile("/", name, {}, true, false);
        node.usedBytes = disk.size;
        node.stream_ops = {
          llseek: node.stream_ops.llseek,
          read(stream, buffer, offset, length, position) {
            const n = Math.max(0, Math.min(length, disk.size - position));
            disk.read(buffer, offset, n, position);
            return n;
          },
        };
      }
      const device = (name, major, ops) => {
        const id = FS.makedev(major, 0);
        FS.registerDevice(id, { open(s) { s.seekable = false; }, close() {}, ...ops });
        return FS.mkdev(name, 0o666, id);
      };
      serial = device("/serial.in", 80, {
        poll: () => (inbox.length ? 1 | 64 : 0),
        read(stream, buffer, offset, length) {
          if (!inbox.length) throw new FS.ErrnoError(6); // try again later
          const n = Math.min(length, inbox.length);
          buffer.set(inbox.splice(0, n), offset);
          return n;
        },
      });
      let line = [];
      device("/serial.out", 81, {
        poll: () => 4 | 256,
        write(stream, buffer, offset, length) {
          for (const byte of buffer.subarray(offset, offset + length)) {
            if (byte === 10) { online(new TextDecoder().decode(Uint8Array.from(line))); line = []; } else line.push(byte);
          }
          return length;
        },
      });
    }],
  });
  send = (text) => { for (const c of text) inbox.push(c.charCodeAt(0)); serial.notifyListeners(1 | 64); };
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
  if (!ready || answer || !queue.length) return;
  const { job, go, tool, file, code } = queue.shift();
  answer = { job, go, at: performance.now(), text: new TextDecoder() };
  send(`${go ? "go:" : ""}${tool} ${file} ${encode(code)}\n`);
}

const encode = (text) => btoa(Array.from(new TextEncoder().encode(text), (b) => String.fromCharCode(b)).join(""));
const bytes = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));
const decode = (text) => new TextDecoder().decode(bytes(text));
