---
name: add-language
description: Add a programming language to the page, or change its programs, description or suggested change. Use for edits to programs/, languages.json or the compilers in nix/.
---

# Add or change a language

## Programs and descriptions

Each language has up to three programs in `programs/<id>/`:

- `hello` prints `Hello, world!`.
- `list` is the shopping list. It prints the same in every language, so that people can compare them.
- `more` shows what the language is known for.

`languages.json` has what the page says. Copy a similar language. These fields aren't obvious:

- `more.try` is the suggested change. `from` has to be in the program exactly once. `then` is `refused` if the compiler rejects the change, `crash` if the program ends with an error, or else a text that it prints.
- `main` is a pattern that finds the main program. Without a match, the page only checks the code and says that there was nothing to run.
- `check` is for languages whose checker is separate from what runs the program.
- `refuses` is a pattern for output that means "rejected", for languages that compile while they run.
- `hello` and `list` are a text to look for if the language can't print the usual output.
- `takes` are the seconds until the first result and until later ones. [Measure them](../check-page/SKILL.md).

Try it with `nix build .#checks.x86_64-linux.programs-<id> -L`. It fails if a program doesn't do what the page says.

## A new compiler

1. In `nix/tools.nix`, add the command that checks a file.
2. In `nix/run/default.nix`, say how a program is built and started. `nix develop` then has both as `check-<id>` and `run-<id>`.
3. If it has a 32-bit version, add it to a computer in `nix/v86/default.nix`. That emulator is faster. Small languages can share `everyday`. Any language that isn't there gets a 64-bit computer of its own.
4. Build its machine with `nix build .#checks.x86_64-linux.machine64-<id> -L`, or `machine32-<computer>`. It runs the page's programs and fails if one ends differently than in the page. If a file is missing there, look at what `nix/qemu/disk.nix` or `root` in `nix/v86/default.nix` leaves out.
5. If a compiler takes long to start, keep it loaded. See `warm` in `nix/tools.nix`.
6. Run its programs [in the browser](../check-page/SKILL.md). `title` and `description` in `site/index.html` say how many languages there are.
