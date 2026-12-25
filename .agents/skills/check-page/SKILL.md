---
name: check-page
description: Open the built page in Chromium to check its looks, accessibility and programs. Use after changes to site/, to the machines in nix/, or to programs that people will see.
---

# Check the page

Run these from the project root. They build the page first and serve it by themselves.

- **Looks:** `nix run .#with-browser -- .agents/skills/check-page/scripts/views.mjs <folder>` saves the page as screenshots, light and dark, from desktop to phone. It also reports accessibility problems, sideways scrolling and errors. Look at the pictures, because it can't judge them.
- **Programs:** `nix run .#with-browser -- .agents/skills/check-page/scripts/programs.mjs rust haskell` presses Run on every program of those languages and tries the change that the page suggests. The names are the ones in the address. Without names it does all of them, which takes minutes and about 10 GB of memory.
- **Waiting times:** `programs.mjs --times <names>` runs one language at a time and prints the `takes` for `languages.json`. Use it when the computer is otherwise idle.

`nix flake check` already runs the programs in the same machines, but outside a browser. If it passes and the browser fails, look at `site/machine-worker.js` for a 32-bit machine and at `site/pc-worker.js` and `nix/qemu/*.patch` for a 64-bit one.
