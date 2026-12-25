# Go's compiler and linker, with its library already compiled. The `go` command
# would do that again on every fresh machine.
{ pkgs, arch }:
pkgs.runCommand "go-kit-${arch}-${pkgs.go.version}" { nativeBuildInputs = [ pkgs.go ]; } ''
  export HOME=$TMPDIR GOCACHE=$TMPDIR/cache GOTOOLCHAIN=local GOOS=linux GOARCH=${arch} CGO_ENABLED=0 GOFLAGS=-trimpath
  mkdir -p $out/bin $out/std
  go build -ldflags='-s -w' -o $out/bin/ cmd/compile cmd/link
  go list -export -f '{{if .Export}}{{.ImportPath}} {{.Export}}{{end}}' std | while read -r package file; do
    mkdir -p "$out/std/$(dirname "$package")"
    cp "$file" "$out/std/$package.a"
    echo "packagefile $package=$out/std/$package.a"
  done > $out/importcfg
  [ "$(wc -l < $out/importcfg)" -gt 150 ]
''
