# The programs that the page starts with (programs/). Each one runs in the sandbox,
# has to finish, and the page shows what it printed. The shopping
# list has to print the same in every language that can. The change that the page
# suggests has to do what the page says about it:
#   refused   the compiler doesn't accept it
#   crash     the program stops with an error
#   or a text that the program then prints
{ pkgs, tools, dir, languages }:
let
  inherit (pkgs) lib;
  extension = l: lib.last (lib.splitString "." l.file);
  code = l: name: builtins.readFile (dir + "/${l.id}/${name}.${extension l}");
  expected = { hello = "Hello, world!\n"; list = "bread: 3\nmilk: 2\napples: 4\nTotal: 9\n"; };

  check = l:
    let
      change = l.more.try;
      parts = lib.splitString change.from (code l "more");
      cases = map (name: { inherit name; code = code l name; exact = if l ? ${name} && name != "more" then "" else expected.${name} or ""; has = if name != "more" then l.${name} or "" else ""; then_ = ""; }) l.programs
        ++ [{ name = "changed"; code = if lib.length parts == 2 then lib.concatStrings [ (lib.head parts) change.to (lib.last parts) ] else throw "${l.id}: the change must fit in one place"; exact = ""; has = ""; then_ = change."then"; }];
    in
    pkgs.runCommand "programs-${l.id}"
      {
        nativeBuildInputs = [ tools.${l.id}.check tools.${l.id}.run pkgs.jq ];
        cases = builtins.toJSON cases;
        passAsFile = [ "cases" ];
      } ''
      export HOME=$TMPDIR/home
      mkdir -p $HOME $out
      wrong() { echo "WRONG ${l.id} $c: $1"; echo "--- it said:"; cat said; failed=1; }
      failed=0
      for c in ${toString (map (c: c.name) cases)}; do
        get() { jq -j --arg c $c ".[] | select(.name == \$c) | .$1" $casesPath; }
        mkdir $c; get code > $c/${l.file}; get exact > exact; get has > has; expect=$(get then_)
        how=done; code=0
        ${lib.optionalString (l.check or false) "(cd $c && check-${l.id} ${l.file}) > said 2>&1 || how=refused"}
        if [ $how = done ]; then (cd $c && run-${l.id} build ${l.file}) > said 2>&1 || how=refused; fi
        if [ $how = done ]; then
          (cd $c && timeout -s KILL 20 run-${l.id} go ${l.file}) > said 2>&1 < /dev/null || { code=$?; how=crash; }
          ${lib.optionalString (l ? refuses) "if [ $how = crash ] && grep -qE ${lib.escapeShellArg (lib.replaceStrings [ "\\d" "\\S" ] [ "[0-9]" "[^[:space:]]" ] l.refuses)} said; then how=refused; fi"}
        fi
        sed -i "s|$PWD/$c/||g" said
        if [ $c = changed ]; then
          case "$expect" in
            refused | crash) [ $how = "$expect" ] || wrong "the change should end in $expect, but it was $how" ;;
            *) { [ $how = done ] && grep -qzF -- "$expect" said; } || wrong "the change should make it print $expect, but it was $how" ;;
          esac
          echo "changed: $how"; head -c 600 said; echo
        else
          [ $how = done ] || wrong "it was $how ($code)"
          if [ -s exact ]; then cmp -s exact said || wrong "it should print $(cat exact)"; fi
          if [ -s has ]; then grep -qF -- "$(cat has)" said || wrong "it should print $(cat has)"; fi
          jq -n --arg name $c --rawfile prints said '{$name, $prints}' > $out/$c.json
        fi
      done
      exit $failed
    '';
  checks = lib.listToAttrs (map (l: lib.nameValuePair l.id (check l)) languages);
in
{
  inherit checks;
  # The same for the machines in the page: they have to run these programs with the
  # same results before they are saved. The shopping list comes last, so what it was
  # compiled to is still there when the page asks for it.
  cases = lib.listToAttrs (map (l: lib.nameValuePair l.id (pkgs.runCommand "cases-${l.id}.json"
    {
      nativeBuildInputs = [ pkgs.jq ];
      about = builtins.toJSON {
        tool = l.id; inherit (l) file; check = l.check or false; refuses = l.refuses or null;
        cases = [{ name = "changed"; code = lib.replaceStrings [ l.more.try.from ] [ l.more.try.to ] (code l "more"); expect = l.more.try."then"; }]
          ++ map (name: { inherit name; code = code l name; }) (lib.remove "list" l.programs ++ lib.intersectLists [ "list" ] l.programs);
      };
      passAsFile = [ "about" ];
    } ''
      jq --slurpfile p <(cat ${checks.${l.id}}/*.json) '.cases |= map(.name as $n | . + ($p[] | select(.name == $n) | {prints}) // .)' $aboutPath > $out
    '')) languages);
  # Everything the page needs to know, with what the programs printed.
  page = pkgs.runCommand "languages.js"
    {
      nativeBuildInputs = [ pkgs.jq ];
      about = builtins.toJSON (map (l: l // { programs = map (name: { inherit name; code = code l name; }) l.programs; }) languages);
      passAsFile = [ "about" ];
    } ''
    cp $aboutPath all
    ${lib.concatMapStrings (l: ''
      jq --arg id ${l.id} --slurpfile p <(cat ${checks.${l.id}}/*.json) \
        'map(if .id == $id then .programs |= map(.name as $n | .prints = ($p[] | select(.name == $n) | .prints)) else . end)' all > next && mv next all
    '') languages}
    { printf 'window.LANGUAGES = '; cat all; printf ';\n'; } > $out
  '';
}
