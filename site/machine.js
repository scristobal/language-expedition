"use strict";
/* Runs compilers and programs. Each language lives on a small Linux computer in WebAssembly, inside
   this tab: a quick 32-bit one if its compiler has a 32-bit version, and otherwise a 64-bit one.
   The 64-bit one needs a web server that sends the two headers in nix/serve.py. */
const Machines = (() => {
  const AT = "./machine/";
  const LIMIT = 300_000, LONGEST = 120_000; // for an answer, and for a program that runs
  // A 32-bit machine takes up to 768 MB of memory and counts as 1, a 64-bit one as 2.
  // Two 64-bit ones only run at the same time on a computer with 8 GB or more.
  const ROOM = (navigator.deviceMemory ?? 4) >= 8 ? 4 : 3;
  const running = new Map();
  let here = {}, jobs = 0, wake = () => {}, change = new Promise((ok) => { wake = ok; });
  const changed = () => { wake(); change = new Promise((ok) => { wake = ok; }); };

  const get = (url) => fetch(url).then((r) => (r.ok ? r.json() : null)).catch(() => null);
  let asked = false; // whether we know what this web server has
  const ready = (async () => {
    if (!location.protocol.startsWith("http")) return;
    here = (await get(AT + "index.json")) ?? {};
  })().finally(() => { asked = true; });

  function choose(tool) {
    const t = here[tool];
    if (t?.machine) return { ...t, size: 1, worker: ["machine-worker.js"] };
    if (t?.pc && crossOriginIsolated) return { ...t.pc, machine: "pc-" + t.pc.machine, id: t.pc.machine, size: 2, worker: ["pc-worker.js", { type: "module" }] };
    return null;
  }

  function stop(m, error) {
    if (running.get(m.id) !== m) return;
    running.delete(m.id);
    m.worker.terminate();
    for (const job of m.jobs.values()) job.done(error ? { error } : { stopped: true });
    m.jobs.clear();
    changed();
  }

  function start({ worker, ...settings }) {
    const m = { id: settings.machine, size: settings.size, worker: new Worker(...worker), jobs: new Map(), ready: false, state: { loading: 0 } };
    running.set(m.id, m);
    m.worker.onmessage = ({ data }) => {
      if (data.total) { m.state = { loading: Math.min(1, data.loaded / data.total), total: data.total }; for (const job of m.jobs.values()) job.note(m.state); }
      if (data.ready) { m.ready = true; for (const job of m.jobs.values()) job.begin(); }
      if (data.broken) stop(m, data.broken);
      if (data.note) m.jobs.get(data.job)?.hear(data.note);
      if (data.done) { const job = m.jobs.get(data.job); m.jobs.delete(data.job); job?.done(data.done); changed(); }
    };
    m.worker.onerror = (e) => stop(m, `The machine crashed: ${e.message}`);
    m.worker.postMessage({ start: { id: m.id, ...settings } });
    return m;
  }

  // Asks a compiler, or with `go` runs the program. `note` hears { waiting },
  // { loading, total } and { thinking }, and while a program runs { going, prints }.
  // The answer is { ok, says, ms }, or for a program { code, why, says, ms }, where
  // why is exit, signal, output, stopped, or build if there was nothing to run.
  function run(tool, file, code, note, go = false) {
    const settings = choose(tool);
    let machine = null, finish, timer, over = false, going = false;
    const answer = new Promise((resolve) => { finish = (r) => { if (over) return; over = true; clearTimeout(timer); resolve(r); }; });
    const cancel = (error = null) => { if (machine) stop(machine, error); finish(error ? { error } : { stopped: true }); };

    (async () => {
      let m;
      while (!(m = running.get(settings.machine)) && !over) {
        const used = [...running.values()].reduce((n, x) => n + x.size, 0);
        if (used + settings.size <= ROOM || !running.size) { m = start(settings); break; }
        const idle = [...running.values()].find((x) => !x.jobs.size);
        if (idle) { stop(idle); continue; }
        note({ waiting: true });
        await change;
      }
      if (over) return;
      machine = m;
      running.delete(m.id); running.set(m.id, m); // the one used last is stopped last
      const id = ++jobs;
      const begin = () => { note({ thinking: true }); timer = setTimeout(() => cancel("Stopped after five minutes without an answer."), LIMIT); };
      const hear = (n) => {
        if (n.going && !going) { going = true; clearTimeout(timer); timer = setTimeout(halt, LONGEST); }
        note(n);
      };
      m.jobs.set(id, { note, hear, begin, done: finish });
      if (m.ready) begin(); else note(m.state);
      m.worker.postMessage({ job: id, go, tool, file, code });
    })();
    // A program can be stopped without losing the machine it runs on.
    function halt() { clearTimeout(timer); timer = setTimeout(cancel, 6000); machine.worker.postMessage({ stop: true }); }
    return { answer, stop: () => (going ? halt() : cancel()) };
  }

  return {
    ready, run,
    can: (tool) => !!choose(tool),
    any: () => Object.keys(here).length > 0,
    known: () => asked,
    // Megabytes to download before the first answer. 0 if it's loaded already.
    size: (tool) => { const m = choose(tool); return m ? Math.round(m.bytes / 1e6) : 0; },
    loaded: (tool) => running.has(choose(tool)?.machine),
  };
})();
