{
  description = "Language Expedition: try programming languages in a browser tab, without installing them";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    rust-overlay.url = "github:oxalica/rust-overlay";
    rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, rust-overlay }:
    let
      system = "x86_64-linux";
      for = system: import nixpkgs { inherit system; overlays = [ rust-overlay.overlays.default ]; };
      pkgs = for system;
      inherit (pkgs) lib;

      tools = import ./nix/tools.nix { inherit pkgs; };
      programs = import ./nix/programs.nix { inherit pkgs tools; dir = ./programs; languages = lib.importJSON ./languages.json; };

      # The computers inside the page. Compilers without a 32-bit version run on a 64-bit one.
      machines32 = import ./nix/v86 { inherit pkgs tools; inherit (programs) cases; pkgs32 = for "i686-linux"; };
      machines64 = import ./nix/qemu/machines.nix { inherit pkgs tools; inherit (programs) cases; without = machines32.languages; };

      # The whole page, for any web server. The large files are links into the Nix store.
      site = pkgs.runCommand "language-expedition" { nativeBuildInputs = [ pkgs.jq ]; } ''
        cp -r ${./site} $out
        chmod -R u+w $out
        cp ${programs.page} $out/languages.js
        mkdir $out/machine
        ln -s ${machines32.page}/* ${machines64.page} $out/machine
        mv $out/machine/*-machines64 $out/machine/pc
        rm $out/machine/index.json
        jq -s add ${machines32.page}/index.json ${machines64.page}/index.json > $out/machine/index.json
        jq -e --argjson all '${builtins.toJSON (lib.attrNames programs.cases)}' 'keys == ($all | sort)' $out/machine/index.json
      '';
    in
    {
      checks.${system} = lib.mapAttrs' (id: lib.nameValuePair "programs-${id}") programs.checks
        // lib.mapAttrs' (id: lib.nameValuePair "machine32-${id}") machines32.machines
        // lib.mapAttrs' (id: lib.nameValuePair "machine64-${id}") machines64.states;

      packages.${system} = {
        # `nix run`, then open http://localhost:8080. Nothing runs on the server.
        default = pkgs.writeShellApplication {
          name = "language-expedition";
          runtimeInputs = [ pkgs.python3 ];
          text = ''
            port=''${1:-8080}
            echo "Language Expedition: http://localhost:$port   (Ctrl + C to stop)"
            exec python3 ${./nix/serve.py} ${site} "$port"
          '';
        };
        inherit site;
        # Runs a script with Node, with what it needs to open the page in Chromium.
        with-browser = pkgs.writeShellApplication {
          name = "with-browser";
          runtimeInputs = [ pkgs.nodejs pkgs.python3 ];
          text = ''
            export PLAYWRIGHT_BROWSERS_PATH=${pkgs.playwright-driver.selectBrowsers { withFirefox = false; withWebkit = false; withFfmpeg = false; }}
            export PLAYWRIGHT=${pkgs.playwright-driver}/index.js
            export AXE=${pkgs.fetchzip {
              url = "https://registry.npmjs.org/axe-core/-/axe-core-4.14.1.tgz";
              hash = "sha256-1EuWLvPcoLK4JSz9cJ1RUQ2J/GTeYGsfa5qKrz7msFk=";
              stripRoot = false;
            }}/package/axe.min.js
            export SITE=${site} SERVE=${./nix/serve.py}
            exec node "$@"
          '';
        };
      };

      # `nix develop`: every language as `check-<id>` and `run-<id>`.
      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = lib.concatMap (t: [ t.check t.run ]) (lib.attrValues tools);
      };
    };
}
