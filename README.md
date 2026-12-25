# Language Expedition

A page to try out 31 programming languages without installing them. You pick a language, change
the program and press Run. The compiler and the program run inside the browser tab, so no server
sees what you write.

## Try it

You need x86-64 Linux and [Nix](https://nixos.org) with flakes enabled.

```
nix run
```

Then open <http://localhost:8080>. If that port is taken, `nix run . -- 8090` uses another one.
The first build takes long, because it compiles an emulator and several compilers.

## Put it on a web server

```
nix build .#site
cp -rL result/ <folder>
```

The folder is a little over 4 GB. A visitor only downloads the parts that a language needs.

The 64-bit computers use threads. Browsers only allow those over HTTPS or from `localhost`, and if
the server sends these two headers with every file, as [nix/serve.py](nix/serve.py) does:

```
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

Without them, the languages on the 32-bit computers still work.

## How it's made

| | |
|---|---|
| `site/` | the page. `machine.js` decides which computer to start, `machine-worker.js` and `pc-worker.js` run them |
| `languages.json` | what the page says about each language, and the change it suggests |
| `programs/<id>/` | the programs: `hello`, `list` (the shopping list) and `more` (what the language is known for) |
| `nix/tools.nix`, `nix/run/` | the compilers, and how a program is started |
| `nix/programs.nix` | runs every program and keeps what it prints, for the page |
| `nix/v86/` | the 32-bit computers, for 15 languages |
| `nix/qemu/` | the 64-bit computers, for the other 16 |

A computer is saved after it ran the page's programs, so its compiler is already loaded when
somebody opens it. The build stops if a program ends or prints differently than the page says:

```
nix flake check                                    # everything
nix build .#checks.x86_64-linux.programs-python    # the programs of one language
```

To change a program or add a language, see [this guide](.agents/skills/add-language/SKILL.md).
[Another one](.agents/skills/check-page/SKILL.md) explains how to test the page in a browser.
[AGENTS.md](AGENTS.md) has the working agreements for coding agents.

## Where the parts come from

The 32-bit computers are [v86](https://github.com/copy/v86). The 64-bit ones are
[QEMU](https://www.qemu.org/), which by itself only runs as WebAssembly with a slow interpreter.
`nix/qemu/wasm-tcg.patch` is [Kohei Tokunaga's work](https://github.com/ktock/qemu-wasm), which
translates the emulated program to WebAssembly while it runs. It has been
[proposed to QEMU](https://patchew.org/QEMU/cover.1769407033.git.ktokunaga.mail@gmail.com) but
isn't part of it yet. `wasm-tcg-faster.patch` was written for this page and makes that several
times faster. It has only been tested with these compilers. QEMU is under the GPL, version 2.

The typefaces are Atkinson Hyperlegible Next and Mono, and JuliaMono for mathematical symbols.
All are under the SIL Open Font License, which is next to them in `site/fonts/`.
