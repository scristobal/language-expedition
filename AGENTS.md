<!-- methodology source="scristobal/north-star" reviewed="r2" name="True North" -->

# Language Expedition

A page to try out programming languages without installing them. The compiler and the program run inside the browser tab.

## Primary directives

1. **Protect the [North Star](#approved-north-star-guidelines).** On conflict, name the guideline or non-goal, explain the trade-off and offer a compatible approach. Pause only the conflicting work. A conflicting request alone leaves the decision in force. Keep proposals separate. Only the owner can approve additions, changes or removals. Record approved wording here before implementation.
2. **Keep the project self-contained.** A fresh checkout must build and run with only Nix, independent of agent skills, local caches and neighboring checkouts.
3. **Preserve the originals.** Work from the [sources](#development), never from what is built out of them. Protect unrelated edits and user data. Commit, push or publish only when requested.
4. **Use focused skills.** Read the relevant [project skill](#project-skills) before changing its area. Extend it first. Add a skill only for distinct, recurring work. Keep its tools alongside it. Repair stale steps within scope and rerun them.
5. **Minimize the instructions required to produce the intended outcome.** Every instruction, skill, tool and permanent test must justify its continued existence. When revising a workflow, remove duplication and retire obsolete steps after checking who uses them.

These directives take precedence over other project guidance. Keep procedures in [Development](#development) or the relevant skill.

## Approved North Star guidelines

1. **Nothing to install.** A browser tab is enough. This rules out accounts and extensions.
2. **Programs run on the visitor's computer.** Their code isn't sent anywhere. This rules out a server, even to speed up slow languages like Scala.
3. **Real compilers.** Each language runs its own tools, even if that means a bigger download and a longer wait. This rules out lighter imitations.
4. **Everything shown was really run.** Outputs, errors and waiting times are measured. This rules out examples written by hand.
5. **The program and its output come first.** The page stays calm around them. This rules out mascots, stories and decoration.
6. **Languages are easy to compare.** Each one starts with the same two small programs, and a third shows what's special about it. Add-ons only need the third. This rules out a language that has only its own showpiece.

### Non-goals

- A full editor with packages and several files.
- Saving work on a server.
- Being part of the exotic types guide.

## Development

- Start in the project root on x86-64 Linux, with Nix and its flakes enabled. Nothing else has to be installed.
- `nix run` builds everything and serves it at <http://localhost:8080>. Press **Run** and the program's output appears next to it. The first build on a computer is long, because it compiles an emulator and several compilers.
- Edit the page in `site/`, the programs in `programs/`, what the page says about a language in `languages.json`, and the compilers and machines in `nix/`. The [README](README.md#how-its-made) has a map.
- What the programs print, and the saved machines, are built from those sources and never kept next to them. A change to the page takes seconds to build. A change to a program also saves its machine again, which takes minutes.

## After every iteration

- Keep reviews read-only unless edits were requested. Skip unrelated builds and captures.
- Choose the smallest check that can expose the likely failure. `nix build .#checks.x86_64-linux.programs-<id>` runs the programs of one language in seconds. Only a browser shows that they also work in the page.
- Show or link the result. State what you checked, what failed and what remains unverified.

## Project skills

- [Check the page](.agents/skills/check-page/SKILL.md) after changes to `site/` or to the machines.
- [Add a language](.agents/skills/add-language/SKILL.md) for new languages, and for changes to programs or their descriptions.
- [Check a clean checkout](.agents/skills/check-clean-checkout/SKILL.md) when setup, dependencies, packaging or cleanup changes.
