"use strict";
const $ = (s, el = document) => el.querySelector(s);
const esc = (t) => t.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const BY_SLUG = new Map(LANGUAGES.map((l) => [l.slug, l])), BY_ID = new Map(LANGUAGES.map((l) => [l.id, l]));
const TITLES = { hello: "Hello", list: "Shopping list", mine: "From the link" };

/* ---- What's on the page: a language, one of its programs, and the text in the editor. */
const now = { lang: null, name: "", code: "", job: null, note: null, seconds: 0, shown: null, trouble: null, live: "" };
const linked = new Map(); // programs that came in a link, per language
const clean = (code) => code.trimEnd() + "\n";
const keyOf = (l, code) => `${l.id}\n${clean(code)}`;
// How a program ended: { end: "done", "refused", "crash", "stopped" or "nothing", prints, … }
const results = new Map();
for (const l of LANGUAGES) for (const p of l.programs) { p.code = p.code.trimEnd(); results.set(keyOf(l, p.code), { end: "done", prints: p.prints, recorded: true }); }

// What you type is kept in this browser, if it allows that.
const kept = {
  key: (l, name) => `language-expedition:${l.slug}/${name}`,
  get(l, name) { try { return localStorage.getItem(this.key(l, name)); } catch { return null; } },
  set(l, name, code) { try { if (code === null) localStorage.removeItem(this.key(l, name)); else localStorage.setItem(this.key(l, name), code); } catch { /* then not */ } },
};
const original = (l, name) => (name === "mine" ? linked.get(l) : l.programs.find((p) => p.name === name)?.code);
const names = (l) => [...(linked.has(l) ? ["mine"] : []), ...l.programs.map((p) => p.name)];
const place = (l, name) => `#/${l.slug}${name === "list" || l.programs.length < 2 ? "" : "/" + name}`;
const titleOf = (l, name) => (name === "more" ? l.more.title : TITLES[name]);

function open(l, name) {
  if (now.job) stop();
  if (!names(l).includes(name)) name = names(l).includes("list") ? "list" : names(l)[0];
  Object.assign(now, { lang: l, name, trouble: null, code: kept.get(l, name) ?? original(l, name) });
  now.shown = results.get(keyOf(l, now.code)) ?? null;
  document.title = `${l.name} - Language Expedition`;
  $("#code").value = now.code;
  $("#name").textContent = l.name;
  $("#about").textContent = l.about;
  const a = $("#learn a"); a.textContent = l.learn.title; a.href = l.learn.url;
  $("#examples").replaceChildren(...names(l).map((n) => { const b = document.createElement("button"); b.type = "button"; b.textContent = titleOf(l, n); b.dataset.name = n; return b; }));
  // The same program in another language is one click away.
  for (const x of document.querySelectorAll("nav a")) { const other = BY_SLUG.get(x.dataset.slug); x.href = place(other, other.programs.some((p) => p.name === name) ? name : "list"); }
  $("#pick").value = l.slug;
  $(".scroll").scrollTo(0, 0);
  drawCode(); draw();
}

/* ---- Running */
const loaded = (l) => Machines.can(l.id) && Machines.loaded(l.id);
const hasMain = (l, code) => !l.main || new RegExp(l.main, "im").test(code);

async function run() {
  if (now.job) return stop();
  const l = now.lang, code = clean(now.code), key = keyOf(l, code), file = fileFor(l, code), start = performance.now();
  if (!Machines.can(l.id)) return;
  const job = now.job = { stopped: false, current: null };
  Object.assign(now, { note: null, seconds: 0, trouble: null, live: "" });
  const clock = setInterval(() => { now.seconds++; draw(); }, 1000);
  const note = (n) => { if (now.job !== job) return; if (n.going && !now.note?.going) now.seconds = 0; now.note = n; now.live += n.prints ?? ""; draw(); }; // what it prints comes in pieces
  const step = async (go) => { job.current = Machines.run(l.id, file, code, note, go); const r = await job.current.answer; return r; };
  draw(); say(`Running ${l.name}.`);

  // Some languages need their checker first, and a program without a beginning can only be checked.
  const main = hasMain(l, code);
  let r = null, result = null;
  if (l.check || !main) {
    r = await step(false);
    if (!r.error && !r.stopped) {
      if (!r.ok && r.code !== 0) result = { end: "refused", prints: tidy(r.says) };
      else if (!main) result = { end: "nothing", prints: tidy(r.says) };
    }
  }
  if (!result && !job.stopped && !(r && (r.error || r.stopped))) {
    r = await step(true);
    if (!r.error && !r.stopped) {
      const prints = tidy(r.prints ?? now.live);
      result = r.why === "build" ? { end: "refused", prints: tidy(r.says) }
        : r.why === "stopped" || r.why === "output" ? { end: "stopped", why: r.why, prints }
        : r.code === 0 ? { end: "done", prints }
        : l.refuses && new RegExp(l.refuses, "m").test(prints) ? { end: "refused", prints } : { end: "crash", code: r.code, prints };
      if (r.ms !== undefined) result.seconds = r.ms / 1000;
    }
  }
  clearInterval(clock);
  if (now.job !== job) { if (result) results.set(key, result); return; }
  now.job = null;
  if (result) { results.set(key, result); now.shown = result; now.shownFor = key; }
  else if (r?.error) now.trouble = r.error;
  drawCode(); draw(); marks();
  say(result ? `${stateWords(result)} ${result.prints.slice(0, 300)}` : r?.error ?? "Stopped.");
}
function stop() {
  const job = now.job;
  if (!job) return;
  job.stopped = true;
  const going = now.note?.going;
  job.current?.stop();
  // A program that runs still reports what it printed. Anything else is over now.
  if (!going) { now.job = null; draw(); marks(); }
}
const tidy = (text) => text.replaceAll("/tmp/job/", "").replaceAll("\r", "").trimEnd();

const time = (s) => (s < .1 ? "right away" : `in ${s < 10 ? s.toFixed(1) : Math.round(s)} seconds`);
const SIGNALS = { 4: "it reached a stop instruction", 6: "it gave up", 8: "it tried a calculation that has no result", 9: "it was ended, perhaps for using too much memory", 11: "it touched memory that isn't its own" };
function stateWords(r) {
  const l = now.lang;
  if (r.recorded) return "This is what it printed when we ran it.";
  if (r.end === "done") return r.seconds === undefined ? "Finished." : `Finished ${time(r.seconds)}.`;
  if (r.end === "refused") return `${l.name} didn't accept this program, so it didn't run.`;
  if (r.end === "nothing") return `${l.name} accepts this. It has no main program, so there was nothing to run.`;
  if (r.end === "stopped") return r.why === "output" ? "Stopped, because it printed too much." : "Stopped.";
  return r.code > 128 && SIGNALS[r.code - 128] ? `The program crashed: ${SIGNALS[r.code - 128]}.` : "The program ended with an error.";
}
function busyWords() {
  const n = now.note, l = now.lang, s = now.seconds ? `, ${now.seconds} s` : "";
  return n?.waiting ? "Waiting for another language to finish"
    : n?.going ? `Running${s}`
    : n?.thinking ? `${l.main || l.check ? "Compiling" : "Starting"}${s}`
    : n?.total ? `Downloading ${l.name}: ${Math.round(n.loading * 100)}% of ${Math.round(n.total / 1e6)} MB` : `Starting ${l.name}`;
}

/* ---- Drawing */
function draw() {
  const l = now.lang, key = keyOf(l, now.code), exact = results.get(key), can = Machines.can(l.id);
  if (exact) now.shown = exact;
  const r = now.shown, stale = !now.job && !exact && !!r;
  for (const b of document.querySelectorAll("#examples button")) b.setAttribute("aria-pressed", b.dataset.name === now.name);
  for (const a of document.querySelectorAll("nav a")) if (a.dataset.slug === l.slug) a.setAttribute("aria-current", "page"); else a.removeAttribute("aria-current");

  const button = $("#run");
  button.textContent = now.job ? "Stop" : "Run"; button.classList.toggle("stop", !!now.job); button.disabled = !can && Machines.known();
  $("#reset").hidden = now.code.trimEnd() === original(l, now.name);
  // About how long it takes: the first time, and after that.
  const size = loaded(l) ? 0 : Machines.size(l.id), [first, next] = l.takes, wait = size ? first : next, slow = wait >= 8 ? Math.round(wait / 5) * 5 : 0;
  $("#cost").textContent = now.job ? "" : !can ? (Machines.known() ? (Machines.any() ? `${l.name} needs something that this web server or browser doesn't allow. Other languages may work.` : "This web server only has the page, so programs can't run here.") : "")
    : size ? `The first run downloads ${size} MB${slow ? ` and takes about ${slow} seconds` : ""}.` : slow ? `Takes about ${slow} seconds.` : "Or press Ctrl + Enter.";

  const bad = !now.job && !stale && (now.trouble || ["refused", "crash"].includes(r?.end));
  $("#state").textContent = now.job ? busyWords() : now.trouble ? now.trouble : !r ? "Press Run to see what it does." : stale ? "This is from before your change." : stateWords(r);
  $("#state").classList.toggle("bad", !!bad);
  $(".output").classList.toggle("stale", stale || (!!now.job && !now.note?.going));
  const paper = $("#prints"), going = now.note?.going && now.job, end = paper.scrollHeight - paper.scrollTop - paper.clientHeight < 8;
  const text = going ? tidy(now.live) : !r || now.trouble ? "" : tidy(r.prints) || (r.end === "done" ? "It printed nothing." : "");
  if (paper.textContent !== text) paper.textContent = text;
  paper.setAttribute("aria-label", `What the ${l.name} program printed`);
  if (going && end) paper.scrollTop = paper.scrollHeight;

  // The suggestion belongs to the third program, for as long as it still fits.
  const t = l.more.try, idea = $("#idea"), fits = now.name === "more" && now.code.split(t.from).length === 2 && !(t.to && now.code.includes(t.to) && t.to.includes(t.from));
  idea.hidden = !(now.name === "more" && (fits || now.code.trimEnd() === original(l, "more")));
  if (!idea.hidden) { $("span", idea).innerHTML = "Something to try: " + esc(t.text[0].toLowerCase() + t.text.slice(1)).replace(/`([^`]+)`/g, "<code>$1</code>"); $("button", idea).hidden = !fits || !!now.job || !can; }
}
function drawCode() {
  const l = now.lang, r = results.get(keyOf(l, now.code)), at = r && ["refused", "crash"].includes(r.end) ? lineIn(r.prints, fileFor(l, now.code)) : 0;
  const html = paint(l, now.code + "\n").split("\n").slice(0, -1);
  $("#paint").innerHTML = html.map((x, i) => (i + 1 === at ? `<span class="at">${x || " "}</span>` : x)).join("\n") + "\n";
  $("#lines").innerHTML = html.map((_, i) => (i + 1 === at ? `<span class="at">${i + 1}</span>` : i + 1)).join("\n");
  $("#code").setAttribute("aria-label", `${l.name} program`);
}
// A dot for every language that would start right away.
function marks() {
  for (const a of document.querySelectorAll("nav a")) {
    const on = loaded(BY_SLUG.get(a.dataset.slug)), dot = $(".loaded", a);
    if (on && !dot) a.insertAdjacentHTML("beforeend", '<span class="loaded" role="img" aria-label="loaded"></span>'); else if (!on) dot?.remove();
  }
}
const say = (text) => { $("#status").textContent = text; };

/* ---- Programs: file names, the line that a message is about, and colours */
function fileFor(l, code) {
  const found = {
    javac: /\bpublic\s+(?:\w+\s+)*(?:class|interface|record|enum)\s+(\w+)/,
    gnat: /^\s*(?:procedure|function|package(?:\s+body)?)\s+(\w+)/im,
    agda: /^\s*module\s+([\w-]+)\s+where/m, idris2: /^\s*module\s+(\w+)\s*$/m, fstar: /^\s*module\s+(\w+)\s*$/m,
  }[l.id]?.exec(code)?.[1];
  return !found ? l.file : (l.id === "gnat" ? found.toLowerCase() : found) + l.file.slice(l.file.lastIndexOf("."));
}
function lineIn(says, file) {
  const f = file.replace(/[.*+]/g, "\\$&"), module = file.replace(/\.\w+$/, "");
  const all = [...says.matchAll(new RegExp(`${f}[:(](\\d+)|${f}", lines? (\\d+)|\\b${module}:(\\d+):|near line (\\d+)`, "g"))];
  // Python lists the calls that led to an error, and the last one is where it happened.
  const m = /Traceback/.test(says) ? all.at(-1) : all[0];
  return m ? +(m[1] ?? m[2] ?? m[3] ?? m[4]) : 0;
}
const DASH = /--(?![-|>]).*|\{-[\s\S]*?-\}/, SLASH = /\/\/.*|\/\*[\s\S]*?\*\//, ML = /\(\*[\s\S]*?\*\)/, HASH = /#.*/;
const COMMENTS = { ghc: DASH, "liquid-haskell": DASH, agda: DASH, idris2: DASH, lean: /--.*|\/-[\s\S]*?-\//, gnat: /--.*/, futhark: /--.*/, sql: /--.*/, lua: /--\[\[[\s\S]*?\]\]|--.*/, python: HASH, pyright: HASH, ruby: /#(?!\{).*/, ocaml: ML, oxcaml: ML, fstar: /\/\/.*|\(\*[\s\S]*?\*\)/ };
const LETTERS = new Set(["python", "pyright", "javascript", "tsc", "tsc-effect", "ruby", "lua", "sql"]); // where '…' is a text
const WORDS = "abstract and as assert async await begin break by case catch chan class const constant constructor continue def default defer deriving do elif else elsif end ensures enum effect except export extends extension field fn final finally for foreach forall from fun func function go guard handle if impl implements import in inductive interface is lambda let local loop match method mod module mut mutable new not null of open or override package pass permits postulate print procedure protocol public private raise range rec record repeat requires rescue resume return returns sealed select self static struct structure switch then theorem this throw throws total trait try type union unless unsafe until use using val var void when where while with yield";
const SQL = "create table insert into values select from where group order by having as join on left inner outer and or not null primary key references update set delete limit desc asc distinct union all case when then else end text integer real view with over partition index drop begin commit";
const KEYWORDS = new Map(LANGUAGES.map((l) => [l.id, new Set((l.id === "sql" ? SQL : WORDS).split(" "))]));
for (const id of ["ghc", "liquid-haskell", "agda", "idris2"]) for (const w of ["data", "infix", "infixl", "infixr"]) KEYWORDS.get(id).add(w);
KEYWORDS.get("python").delete("print"); KEYWORDS.get("pyright").delete("print"); for (const id of ["lua", "swiftc", "agda", "lean"]) KEYWORDS.get(id).delete("print");
function paint(l, code) {
  const letter = LETTERS.has(l.id) ? /'(?:\\.|[^'\\\n])*'/ : /'(?:\\.|[^'\\\n])'/;
  const parts = new RegExp([`(?<c>${(COMMENTS[l.id] ?? SLASH).source})`, `(?<s>"(?:\\\\.|[^"\\\\\\n])*"|${letter.source}${/^(javascript|tsc)/.test(l.id) ? "|`(?:\\\\.|[^`\\\\])*`" : ""})`, "(?<w>[\\p{L}_][\\p{L}\\p{N}_]*)", "(?<n>\\b\\d[\\d_.]*\\b)"].join("|"), "gu");
  const words = KEYWORDS.get(l.id), any = l.id === "sql" || l.id === "gnat";
  let html = "", from = 0;
  // A comment or text over several lines is closed and opened again on each of them.
  const span = (kind, text) => esc(text).split("\n").map((x) => `<span class="${kind}">${x}</span>`).join("\n");
  for (const m of code.matchAll(parts)) {
    const { c, s, w, n } = m.groups;
    html += esc(code.slice(from, m.index)) + (c ? span("c", c) : s || n ? span("s", m[0]) : words.has(any ? w.toLowerCase() : w) && !/[.:]$/.test(code.slice(0, m.index)) ? `<b>${esc(w)}</b>` : esc(w));
    from = m.index + m[0].length;
  }
  return html + esc(code.slice(from));
}

/* ---- The editor */
function edited(code) {
  now.code = code; now.trouble = null;
  kept.set(now.lang, now.name, code.trimEnd() === original(now.lang, now.name) ? null : code);
  drawCode(); draw();
}
const area = $("#code");
area.addEventListener("input", () => edited(area.value));
let leaving = false;
area.addEventListener("keydown", (e) => {
  const insert = (text) => { e.preventDefault(); document.execCommand("insertText", false, text); };
  if (e.key === "Enter" && (e.ctrlKey || e.metaKey)) { e.preventDefault(); return now.job ? undefined : run(); }
  if (e.key === "Escape") { leaving = true; return; }
  if (e.key === "Tab" && !leaving && !e.shiftKey && !e.ctrlKey && !e.altKey) insert(indentOf(now.lang));
  else if (e.key === "Enter" && !e.shiftKey && !e.isComposing) {
    const line = area.value.slice(area.value.lastIndexOf("\n", area.selectionStart - 1) + 1, area.selectionStart);
    insert("\n" + /^[ \t]*/.exec(line)[0] + (/[{([:]\s*$/.test(line) ? indentOf(now.lang) : ""));
  }
  if (e.key !== "Tab") leaving = false;
});
const indentOf = (l) => (l.id === "go" ? "\t" : /^(python|pyright|rustc|flux|javac|c$|swiftc)/.test(l.id) ? "    " : "  ");
function replace(code) { area.focus({ preventScroll: true }); area.select(); document.execCommand("insertText", false, code); if (area.value !== code) { area.value = code; edited(code); } area.setSelectionRange(0, 0); }

/* ---- Links. "#/haskell/hello" is one of the programs here, and "#~…" contains a program of its own. */
const pack = async (bytes, Stream) => new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(new Stream("deflate-raw"))).arrayBuffer());
const link = async () => {
  if (now.code.trimEnd() === original(now.lang, now.name) && now.name !== "mine") return place(now.lang, now.name);
  const bytes = await pack(new TextEncoder().encode(JSON.stringify({ language: now.lang.slug, code: now.code })), CompressionStream);
  return "#~" + btoa(Array.from(bytes, (x) => String.fromCharCode(x)).join("")).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};
async function follow() {
  const hash = decodeURIComponent(location.hash.slice(1));
  if (hash.startsWith("~")) {
    try {
      const bytes = Uint8Array.from(atob(hash.slice(1).replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
      const { language, code } = JSON.parse(new TextDecoder().decode(await pack(bytes, DecompressionStream)));
      const l = BY_SLUG.get(language) ?? BY_ID.get(language);
      if (!l || typeof code !== "string") throw 0;
      linked.set(l, code.trimEnd()); kept.set(l, "mine", null);
      return open(l, "mine");
    } catch { open(BY_SLUG.get("python"), "list"); now.trouble = "This link is damaged or incomplete, so here is another program."; now.shown = null; return draw(); }
  }
  const [, slug, name] = hash.split("/");
  open(BY_SLUG.get(slug) ?? BY_SLUG.get("python"), name ?? "list");
}

/* ---- The list, the buttons, and the start */
const groups = [...new Set(LANGUAGES.map((l) => l.group))].map((g) => [g, LANGUAGES.filter((l) => l.group === g)]);
$("#languages").innerHTML = groups.map(([g, ls]) => `<h2>${g}</h2><ul>${ls.map((l) => `<li><a data-slug="${l.slug}" href="${place(l, "list")}">${esc(l.name)}</a></li>`).join("")}</ul>`).join("");
$("#pick").innerHTML = groups.map(([g, ls]) => `<optgroup label="${g}">${ls.map((l) => `<option value="${l.slug}">${esc(l.name)}</option>`).join("")}</optgroup>`).join("");
$("#pick").addEventListener("change", (e) => { location.hash = $(`nav a[data-slug="${e.target.value}"]`).hash; });
$("#examples").addEventListener("click", (e) => { const n = e.target.dataset.name; if (n === "mine") { open(now.lang, n); } else if (n) location.hash = place(now.lang, n); });
$("#run").addEventListener("click", run);
$("#reset").addEventListener("click", () => { replace(original(now.lang, now.name)); $("#run").focus(); });
$("#idea button").addEventListener("click", () => { const t = now.lang.more.try; replace(now.code.replace(t.from, () => t.to)); run(); $("#run").focus(); });
$("#share").addEventListener("click", async () => {
  const hash = await link(), b = $("#share");
  if (location.hash !== hash) history.replaceState(null, "", hash);
  const local = /^(localhost|127\.|\[::1\])/.test(location.host);
  try { await navigator.clipboard.writeText(location.href); b.textContent = "Copied"; say(local ? "Copied. This link only works on this computer." : "Copied."); if (local) $("#cost").textContent = "Copied. It only works on this computer, because that's where this page is running."; }
  catch { b.textContent = "Copy it from the address bar"; }
  setTimeout(() => { b.textContent = "Copy link"; if (local) draw(); }, 4000);
});
addEventListener("hashchange", follow);
follow();
Machines.ready.then(() => {
  if (now.lang) draw(); // a program from a link may still be unpacking
});
