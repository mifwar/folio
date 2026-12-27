#!/bin/bash
# Tests release.sh and folio-update in a temporary HOME with a stub blood, gh and curl.
# Never touches the real install, GitHub or launchd. Needs cc.
# shellcheck disable=SC2016,SC2034,SC2001 # checks passed to eval are quoted on purpose
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
T=$(cd "$(mktemp -d)" && pwd -P)
folio_pid=""
stop_folio() { [ -z "$folio_pid" ] || { kill "$folio_pid"; wait "$folio_pid"; } 2>/dev/null || true; }
cleanup() { stop_folio; rm -rf "$T"; }
trap cleanup EXIT

export HOME="$T/home" FAKE="$T/releases"
export GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1
APP="$HOME/Applications/Folio.app"
BIN="$APP/Contents/MacOS/folio"
CLI="$HOME/.local/bin/folio"
STATE="$HOME/Library/Application Support/folio-update"
mkdir -p "$HOME/.local/bin" "$HOME/.blood/bin" "$FAKE"
git config --global user.name test
git config --global user.email test@example.invalid
git config --global init.defaultBranch main

passed=0
failed=0
out=""
ok() { # ok NAME COMMAND...
  local name=$1
  shift
  if "$@" >/dev/null 2>&1; then
    passed=$((passed + 1)); echo "ok   $name"
  else
    failed=$((failed + 1)); echo "FAIL $name"; echo "$out" | sed 's/^/     | /'
  fi
}
not() { ! "$@"; }
says() { grep -Fq -- "$1" <<<"$out"; }
# Run something, keeping its output in $out and exit code in $rc.
run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
# folio-update exactly as launchd would start it.
upd_from() { run env -i HOME="$HOME" FAKE="$FAKE" FOLIO_LAUNCHCTL="$T/launchctl" FOLIO_CURL="$T/curl" FOLIO_OPEN="$T/open" /bin/bash "$@"; }
upd() { upd_from "$repo/scripts/folio-update" "$@"; }
version() { plutil -extract CFBundleShortVersionString raw -o - "$1/Contents/Info.plist" 2>/dev/null; }
at() { [ "$(version "$APP")" = "$1" ] && codesign --verify --deep --strict "$APP"; }
rc_is() { [ "$rc" = "$1" ]; }

# --- stubs
cat >"$HOME/.local/bin/gh" <<'END'
#!/bin/bash
set -e
case "$1 $2" in
  "release create")
    tag=$3; mkdir "$FAKE/$tag"; echo "$*" >"$FAKE/$tag/args"
    for a in "$@"; do [ ! -f "$a" ] || cp "$a" "$FAKE/$tag/"; done
    git tag "$tag"; git push -q origin "$tag"; echo "$tag" >"$FAKE/latest" ;;
  *) exit 9 ;;
esac
END
cat >"$HOME/.blood/bin/blood" <<'END'
#!/bin/bash
[ "$1" != "${BLOOD_FAIL:-}" ] || exit 1
[ "$1" != build ] || cp "$FAKE/../folio-bin" "$4"
END
cat >"$T/curl" <<'END'
#!/bin/bash
[ ! -e "$FAKE/offline" ] || exit 6
while [ $# -gt 1 ]; do [ "$1" != -o ] || to=$2; shift; done
case "$1" in
  https://github.com/mifwar/folio/releases/latest) printf 'https://github.com/mifwar/folio/releases/tag/%s' "$(cat "$FAKE/latest")" ;;
  https://github.com/mifwar/folio/releases/download/*)
    echo "$1" >>"$FAKE/downloads"
    [ ! -e "$FAKE/fail" ] || { echo partial >"$to"; exit 22; }
    cp "$FAKE/${1#*/releases/download/}" "$to" ;;
  *) exit 3 ;;
esac
END
for stub in launchctl open; do printf '#!/bin/bash\necho "$*" >>"%s/%s.log"\n' "$T" "$stub" >"$T/$stub"; done
chmod +x "$HOME/.local/bin/gh" "$HOME/.blood/bin/blood" "$T/launchctl" "$T/curl" "$T/open"
printf '#include <unistd.h>\nint main(void){sleep(60);return 0;}\n' >"$T/folio.c"
cc -o "$T/folio-bin" "$T/folio.c"

# --- release.sh, in a throwaway clone
git init -q --bare "$T/origin.git"
mkdir "$T/src"
cp -R "$repo/scripts" "$repo/packaging" "$repo/assets" "$repo/package.blood" "$repo/.gitignore" "$T/src/"
cd "$T/src"
git init -q
git remote add origin "$T/origin.git"
release() { run env PATH="$HOME/.local/bin:$PATH" /bin/bash scripts/release.sh "$@"; }
set_version() {
  sed -i '' "s/version: \".*\"/version: \"$1\"/" package.blood
  git add -A; git commit -qm "$1"; git push -q origin main
}
set_version 0.1.0

touch stray; release
ok "release: refuses a dirty tree" says "has changes"
rm stray
git commit -q --allow-empty -m ahead; release
ok "release: refuses an unpushed commit" says "does not match origin/main"
git push -q origin main
git switch -qc other; release
ok "release: refuses another branch" says "not on main"
git switch -q main
for step in check test build; do
  BLOOD_FAIL=$step release
  ok "release: stops when $step fails" not rc_is 0
done
ok "release: nothing published after failures" not test -e "$FAKE/latest"
release --dry-run
ok "release: dry run publishes nothing" not test -e "$FAKE/latest"
release
ok "release: publishes" rc_is 0
ok "release: tags the commit that was built" grep -Fq -- "--target $(git rev-parse HEAD)" "$FAKE/v0.1.0/args"
ok "release: includes folio-update for new Macs" cmp scripts/folio-update "$FAKE/v0.1.0/folio-update"
release
ok "release: refuses a version already released" says "is not newer"
for v in 0.2.0 0.10.0 0.11.0; do set_version "$v"; release; done
cd "$T"
latest() { echo "v$1" >"$FAKE/latest"; }

# --- folio-update
latest 0.1.0; upd
ok "first install" at 0.1.0
ok "first install: bundle has its icon and updater" eval '[ -s "$APP/Contents/Resources/AppIcon.icns" ] && cmp "$APP/Contents/Resources/folio-update" "$repo/scripts/folio-update"'
ok "first install: CLI is the app's binary" cmp "$CLI" "$BIN"

rm "$CLI"; echo old-cli >"$CLI"
mkdir -p "$HOME/.config/folio" "$HOME/obsidian-vault"
echo keys >"$HOME/.config/folio/keybindings.conf"; echo note >"$HOME/obsidian-vault/a.md"
before=$(cd "$HOME" && find .config obsidian-vault -exec stat -f '%N %m %i' {} +)
echo old-script >"$HOME/.local/bin/folio-update"
latest 0.2.0; upd
ok "update" at 0.2.0
ok "update: the updater updates itself" cmp "$HOME/.local/bin/folio-update" "$repo/scripts/folio-update"
ok "update: CLI follows, old one kept" test "$(readlink "$CLI")$(cat "$STATE/original-cli")" = "${BIN}old-cli"
ok "update: previous version kept" test "$(version "$STATE/previous")" = 0.1.0
ok "update: config and vault untouched" test "$before" = "$(cd "$HOME" && find .config obsidian-vault -exec stat -f '%N %m %i' {} +)"

n=$(wc -l <"$FAKE/downloads"); inode=$(stat -f %i "$BIN"); upd
ok "already current: says so" says "0.2.0 is current"
ok "already current: no download, same files" test "$(wc -l <"$FAKE/downloads")$(stat -f %i "$BIN")" = "$n$inode"

latest 0.10.0
"$BIN" & folio_pid=$!
sleep 0.5; upd
ok "running: not updated" at 0.2.0
ok "running: says so and is left alone" eval 'says "Folio is running" && kill -0 $folio_pid'
ok "running: tells Folio what is waiting" test "$(cat "$STATE/available")" = 0.10.0
upd --rollback
ok "running: rollback refused" eval 'says "close it first" && at 0.2.0'
cp "$BIN" "$T/copy"; mv -f "$T/copy" "$BIN"; upd
ok "running: noticed after its binary was replaced" says "Folio is running"
stop_folio
"$CLI" & folio_pid=$!
sleep 0.5; upd
ok "running: noticed when started from the CLI" says "Folio is running"
stop_folio
# Another Folio stays open from here on; it must not hold up this install.
mkdir -p "$T/elsewhere/Folio.app/Contents/MacOS"
cp "$T/folio-bin" "$T/elsewhere/Folio.app/Contents/MacOS/folio"
"$T/elsewhere/Folio.app/Contents/MacOS/folio" & folio_pid=$!

rejected() { [ "$rc" = 1 ] && says "$1" && at 0.2.0 && [ ! -e "$STATE/staged" ] && [ "$(version "$STATE/previous")" = 0.1.0 ]; }
good="$FAKE/v0.10.0"; cp -R "$good" "$T/good"
restore() { rm -rf "$good"; cp -R "$T/good" "$good"; }
repack() { # zip $T/bad/Folio.app as 0.10.0 with a matching checksum
  rm "$good/Folio-0.10.0.zip"; ditto -c -k --keepParent "$T/bad/Folio.app" "$good/Folio-0.10.0.zip"
  (cd "$good" && shasum -a 256 Folio-0.10.0.zip >Folio-0.10.0.zip.sha256); rm -rf "$T/bad"
}
unpack() { ditto -x -k "$1" "$T/bad"; }

echo x >>"$good/Folio-0.10.0.zip"; upd
ok "bad checksum" rejected "checksum does not match"
restore; : >"$good/Folio-0.10.0.zip.sha256"; upd
ok "empty checksum" rejected "checksum does not match"
restore; unpack "$good/Folio-0.10.0.zip"; echo x >>"$T/bad/Folio.app/Contents/Resources/AppIcon.icns"; repack; upd
ok "bad signature" rejected "signature is not valid"
restore; unpack "$FAKE/v0.1.0/Folio-0.1.0.zip"; repack; upd
ok "wrong version in the zip" rejected "wrong bundle id or version"
restore; unpack "$good/Folio-0.10.0.zip"
plutil -replace CFBundleIdentifier -string com.example.other "$T/bad/Folio.app/Contents/Info.plist"
codesign --force --sign - "$T/bad/Folio.app" 2>/dev/null; repack; upd
ok "wrong bundle id in the zip" rejected "wrong bundle id or version"
restore; touch "$FAKE/fail"; upd
ok "failed download" rejected "download failed"
ok "failed download: tells Folio" grep -q "update failed: download failed" "$STATE/last-message"
rm "$FAKE/fail"
touch "$FAKE/offline"; upd
ok "offline" rejected "could not reach GitHub"
rm "$FAKE/offline"

lockf -k "$STATE/lock" sleep 2 & sleep 0.5; upd
ok "two runs at once: the second gives up" eval 'rc_is 75 && says "another folio-update" && at 0.2.0'
wait $!

"$BIN" & quitting=$!
(sleep 1.5; kill "$quitting") &
upd --after-quit
ok "after quit: waits for Folio to go, then updates; another Folio.app elsewhere is fine" at 0.10.0
ok "after quit: nothing left waiting" eval '[ ! -e "$STATE/available" ] && grep -q "0.2.0 -> 0.10.0" "$STATE/last-message"'
ok "after quit: Folio stays closed" not test -e "$T/open.log"
upd --rollback
ok "rollback" at 0.2.0
ok "rollback: the CLI follows" cmp "$CLI" "$BIN"
upd
ok "automatic run does not undo a rollback" eval 'at 0.2.0 && says "waiting for a newer release"'
latest 0.11.0; upd
ok "a newer release installs after a rollback" at 0.11.0
upd --rollback; rm "$STATE/held-version"; upd --restart
ok "restart: updates, then opens Folio" eval 'at 0.11.0 && [ "$(cat "$T/open.log")" = "$APP" ]'
upd --rollback; rm "$STATE/held-version"; touch "$FAKE/fail"; upd --restart; rm "$FAKE/fail"
ok "restart: opens Folio even if the update failed" eval 'at 0.2.0 && [ "$(wc -l <"$T/open.log")" -eq 2 ]'
latest 0.11.0; upd
latest 0.1.0; upd
ok "never downgrades" at 0.11.0

# An app kept elsewhere updates itself with its own copy of the script.
mkdir -p "$T/my apps"; ditto -x -k "$FAKE/v0.10.0/Folio-0.10.0.zip" "$T/my apps"
latest 0.11.0; upd_from "$T/my apps/Folio.app/Contents/Resources/folio-update"
ok "own copy: updates the app it is in" eval '[ "$(version "$T/my apps/Folio.app")" = 0.11.0 ]'
upd; # points the CLI back

latest 0.11.0
mv "$APP" "$STATE/outgoing"; upd
ok "interrupted after moving the old app: put back" eval 'at 0.11.0 && [ ! -e "$STATE/outgoing" ]'
cp -R "$APP" "$STATE/outgoing"; upd
ok "interrupted after moving the new app in: finished" eval 'at 0.11.0 && [ "$(version "$STATE/previous")" = 0.11.0 ] && [ ! -e "$STATE/outgoing" ]'

plist="$HOME/Library/LaunchAgents/com.mifwar.folio-update.plist"
upd --install-agent
ok "install agent" eval 'plutil -lint "$plist" && grep -Fq "bootstrap gui/$UID $plist" "$T/launchctl.log"'
upd --uninstall-agent
ok "uninstall agent" eval '[ ! -e "$plist" ] && tail -1 "$T/launchctl.log" | grep -q bootout'

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
