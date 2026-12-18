#!/bin/sh
# Linux smoke test for the website installer's generated menu launcher.
# Needs gio and desktop-file-validate; installs only a fixture into a temporary home.
set -eu

here="$(CDPATH='' cd -- "$(dirname -- "$0")/../../site" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_DATA_HOME="$work/data" TMPDIR="$work"
export FIXTURE="$work"
mkdir -p "$HOME" "$work/bin" "$work/archive"

# Keep the installer, tar extraction and real checksum verification unchanged.
# Substitute only the network responses, using the real public asset names.
cat >"$work/bin/curl" <<'CURL'
#!/bin/sh
set -eu
output=
while [ "$#" -gt 1 ]; do
  case "$1" in
    -o) output="$2"; shift ;;
    --proto|--retry) shift ;;
  esac
  shift
done
case "$1" in
  https://api.github.com/repos/danieldaeschle/rusty-teams/releases/latest) cat "$FIXTURE/release.json" ;;
  https://github.com/danieldaeschle/rusty-teams/releases/download/v0.11.0/*)
    cp "$FIXTURE/${1##*/}" "$output" ;;
  *) printf 'Unexpected URL: %s\n' "$1" >&2; exit 1 ;;
esac
CURL
cat >"$work/archive/teams" <<'APP'
#!/bin/sh
printf '%s\n' "$0" >"$FIXTURE/launched"
APP
chmod +x "$work/bin/curl" "$work/archive/teams"
asset=rusty-teams-v0.11.0-linux-amd64.tar.gz
tar -czf "$work/$asset" -C "$work/archive" teams
(cd "$work" && sha256sum "$asset" >SHA256SUMS)
base=https://github.com/danieldaeschle/rusty-teams/releases/download/v0.11.0
printf '{ "assets": [{"browser_download_url": "%s/%s"}, {"browser_download_url": "%s/SHA256SUMS"}] }\n' "$base" "$asset" "$base" >"$work/release.json"

desktop="$XDG_DATA_HOME/applications/rusty-teams.desktop"
for folder in 'Rusty Teams' 'Rusty Teams \ "custom" $5 `local`'; do
  prefix="$work/$folder"
  rm -f "$work/launched"
  PATH="$work/bin:$PATH" sh "$here/install.sh" --prefix "$prefix"
  test -x "$prefix/teams"

  desktop-file-validate "$desktop"
  gio launch "$desktop"
  for _ in 1 2 3 4 5; do
    [ -s "$work/launched" ] && break
    sleep 1
  done
  test "$(cat "$work/launched")" = "$prefix/teams"
done
echo 'website installer menu launcher ok'
