/* What programs expect from Node or a browser and QuickJS doesn't have: a
   console that shows values the way Node does, timers, `process` and `require`. */
{
  const { std, os } = globalThis;
  delete globalThis.std; delete globalThis.os;
  const text = (f, s) => { f.puts(s); f.flush(); };

  const quote = (s) => (s.includes("'") ? JSON.stringify(s) : `'${JSON.stringify(s).slice(1, -1).replaceAll('\\"', '"')}'`);
  const key = (k) => (typeof k === "symbol" ? `[${String(k)}]` : /^[A-Za-z_$][\w$]*$/.test(k) ? k : quote(k));
  function show(x, depth = 0, above = []) {
    if (typeof x === "string") return quote(x);
    if (typeof x === "bigint") return `${x}n`;
    if (Object.is(x, -0)) return "-0";
    if (typeof x === "function") return `[${/^class\b/.test(Function.prototype.toString.call(x)) ? "class" : "Function:"} ${x.name || "(anonymous)"}]`;
    if (typeof x !== "object" || x === null) return String(x);
    if (above.includes(x)) return "[Circular *1]";
    if (x instanceof Error) return `${x}${x.stack ? "\n" + x.stack.trimEnd() : ""}`;
    if (x instanceof Date) return isNaN(x) ? "Invalid Date" : x.toISOString();
    if (x instanceof RegExp) return String(x);
    const array = Array.isArray(x) || (ArrayBuffer.isView(x) && !(x instanceof DataView));
    const name = Object.getPrototypeOf(x) === null ? "[Object: null prototype]" : x.constructor?.name ?? "Object";
    if (depth > 2) return array ? "[Array]" : `[${name}]`;
    const inside = (y) => show(y, depth + 1, [...above, x]);
    let parts, title = name === "Object" || name === "Array" ? "" : name + " ";
    if (array) {
      parts = Array.from(x.length > 100 ? x.slice(0, 100) : x, inside);
      if (x.length > 100) parts.push(`... ${x.length - 100} more items`);
      if (title) title = `${name}(${x.length}) `;
    } else if (x instanceof Map) { parts = Array.from(x, ([k, v]) => `${inside(k)} => ${inside(v)}`); title = `Map(${x.size}) `; }
    else if (x instanceof Set) { parts = Array.from(x, inside); title = `Set(${x.size}) `; }
    else if (x instanceof Promise) parts = ["…"];
    else parts = Reflect.ownKeys(x).filter((k) => Object.prototype.propertyIsEnumerable.call(x, k)).map((k) => {
      const d = Object.getOwnPropertyDescriptor(x, k);
      return `${key(k)}: ${"value" in d ? inside(d.value) : "[Getter]"}`;
    });
    const [from, to] = array ? "[]" : "{}";
    if (!parts.length) return title + from + to;
    const line = parts.join(", "), indent = "  ".repeat(depth + 1);
    return line.length > 72 || line.includes("\n") ? `${title}${from}\n${indent}${parts.join(`,\n${indent}`)}\n${indent.slice(2)}${to}` : `${title}${from} ${line} ${to}`;
  }
  function format(first, ...rest) {
    if (typeof first === "string" && rest.length) first = first.replace(/%[sdifoOj%]/g, (m) => {
      if (m === "%%") return "%";
      if (!rest.length) return m;
      const x = rest.shift();
      return m === "%d" ? String(Number(x)) : m === "%i" ? String(parseInt(x)) : m === "%f" ? String(parseFloat(x)) : m === "%j" ? JSON.stringify(x) : m === "%s" && typeof x !== "object" ? String(x) : show(x);
    });
    return [first, ...rest].map((x) => (typeof x === "string" ? x : show(x))).join(" ");
  }
  let indent = "";
  const line = (...a) => text(std.out, (a.length ? format(...a) : "").replace(/^/gm, indent) + "\n");
  const counts = {}, clocks = {};
  globalThis.console = {
    log: line, info: line, debug: line, warn: line, error: line, dir: (x) => line(x), table: (x) => line(x), trace: (...a) => line("Trace:", ...a),
    assert: (ok, ...a) => { if (!ok) line("Assertion failed" + (a.length ? ":" : ""), ...a); },
    group: (...a) => { if (a.length) line(...a); indent += "  "; }, groupEnd: () => { indent = indent.slice(2); },
    count: (n = "default") => line(`${n}: ${(counts[n] = (counts[n] ?? 0) + 1)}`),
    time: (n = "default") => { clocks[n] = performance.now(); }, timeEnd: (n = "default") => line(`${n}: ${(performance.now() - clocks[n]).toFixed(3)}ms`),
  };

  // Handles are numbers, as in a browser.
  const timers = new Map();
  let last = 0;
  const later = (again) => (f, ms = 0, ...a) => {
    const id = ++last;
    const start = () => timers.set(id, os.setTimeout(() => { if (again) start(); else timers.delete(id); f(...a); }, Math.max(again ? 1 : 0, ms)));
    start();
    return id;
  };
  const cancel = (id) => { if (timers.has(id)) os.clearTimeout(timers.get(id)); timers.delete(id); };
  Object.assign(globalThis, { setTimeout: later(false), setInterval: later(true), clearTimeout: cancel, clearInterval: cancel });
  globalThis.setImmediate = (f, ...a) => setTimeout(f, 0, ...a);
  globalThis.queueMicrotask ??= (f) => { Promise.resolve().then(f); };
  globalThis.structuredClone ??= (x) => {
    const done = new Map();
    const copy = (y) => {
      if (typeof y === "function" || typeof y === "symbol") throw new TypeError(`${String(y)} could not be cloned`);
      if (typeof y !== "object" || y === null) return y;
      if (done.has(y)) return done.get(y);
      if (y instanceof Date) return new Date(y);
      if (ArrayBuffer.isView(y)) return y.slice();
      const to = Array.isArray(y) ? [] : y instanceof Map ? new Map() : y instanceof Set ? new Set() : {};
      done.set(y, to);
      if (y instanceof Map) for (const [k, v] of y) to.set(copy(k), copy(v));
      else if (y instanceof Set) for (const v of y) to.add(copy(v));
      else for (const k of Object.keys(y)) to[k] = copy(y[k]);
      return to;
    };
    return copy(x);
  };
  globalThis.TextEncoder ??= class TextEncoder {
    get encoding() { return "utf-8"; }
    encode(s = "") { return Uint8Array.from(unescape(encodeURIComponent(String(s).toWellFormed())), (c) => c.charCodeAt(0)); }
  };
  globalThis.TextDecoder ??= class TextDecoder {
    get encoding() { return "utf-8"; }
    decode(b = new Uint8Array()) { let s = ""; for (const x of new Uint8Array(b.buffer ?? b, b.byteOffset ?? 0, b.byteLength)) s += String.fromCharCode(x); return decodeURIComponent(escape(s)); }
  };
  globalThis.AbortSignal ??= class AbortSignal {
    aborted = false; reason = undefined; onabort = null; #heard = new Set();
    addEventListener(_, f) { this.#heard.add(f); }
    removeEventListener(_, f) { this.#heard.delete(f); }
    throwIfAborted() { if (this.aborted) throw this.reason; }
    _abort(reason = new Error("This operation was aborted")) { if (this.aborted) return; this.aborted = true; this.reason = reason; this.onabort?.({ target: this }); for (const f of this.#heard) f({ target: this }); }
  };
  globalThis.AbortController ??= class AbortController { signal = new AbortSignal(); abort(r) { this.signal._abort(r); } };
  globalThis.global = globalThis;
  globalThis.process = {
    argv: ["node", "may"], env: {}, platform: "linux", pid: 1, version: "v24.0.0", versions: { node: "24.0.0" }, exitCode: undefined,
    stdout: { write: (s) => { text(std.out, String(s)); return true; }, isTTY: false }, stderr: { write: (s) => { text(std.out, String(s)); return true; }, isTTY: false },
    stdin: { fd: 0, on() {}, setEncoding() {} }, exit: (code) => std.exit(code ?? 0), cwd: () => "/", on() { return process; }, once() { return process; }, emitWarning() {},
    nextTick: (f, ...a) => queueMicrotask(() => f(...a)), hrtime: Object.assign(() => { const t = performance.now(); return [Math.floor(t / 1e3), Math.floor((t % 1e3) * 1e6)]; }, { bigint: () => BigInt(Math.round(performance.now() * 1e6)) }),
  };

  // Enough of CommonJS for what Agda, Effekt and Idris write.
  const known = {
    process: globalThis.process, os: { platform: () => "linux", EOL: "\n" }, util: { inspect: (x) => show(x), format }, readline: {}, child_process: {},
    fs: { writeSync: (_, s) => { text(std.out, typeof s === "string" ? s : new TextDecoder().decode(s)); return s.length; }, readSync: () => 0 },
  };
  const loaded = {};
  globalThis.require = (name) => {
    name = name.replace(/^node:/, "");
    if (known[name]) return known[name];
    const file = name.replace(/^\.\//, "").replace(/(\.js)?$/, ".js");
    if (loaded[file]) return loaded[file].exports;
    const code = std.loadFile(file);
    if (code === null) throw new Error(`Cannot find module '${name}'`);
    const module = loaded[file] = { exports: {} };
    std.evalScript(`(function (exports, module, require) {${code.replace(/^#!.*/, "")}\n})`)(module.exports, module, require);
    return module.exports;
  };
}
