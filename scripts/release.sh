#!/bin/bash
# Build Folio.app from this repo and publish it as a GitHub Release.
# The version is the one in package.blood. See README, "Releases and updates".
set -euo pipefail
cd "$(dirname "$0")/.."

die() { echo "release: $*" >&2; exit 1; }

dry=""
case "${1:-}" in
  "") ;;
  --dry-run) dry=1 ;; # build and verify the zip in dist/ from any branch; publish nothing
  *) echo "usage: scripts/release.sh [--dry-run]" >&2; exit 2 ;;
esac

BLOOD="$HOME/.blood/bin/blood"
version=$(sed -n 's/^ *version: "\([0-9]*\.[0-9]*\.[0-9]*\)"$/\1/p' package.blood)
[ -n "$version" ] || die "no X.Y.Z version in package.blood"
tag="v$version"

require_clean_main() {
  [ "$(git branch --show-current)" = main ] || die "not on main"
  [ -z "$(git status --porcelain)" ] || die "the working tree has changes"
  git fetch -q origin main
  [ "$(git rev-parse HEAD)" = "$(git rev-parse FETCH_HEAD)" ] || die "main does not match origin/main"
}

if [ -z "$dry" ]; then
  require_clean_main
  released=$(git ls-remote --tags --refs origin 'v*' | sed 's|.*/v||')
  newest=$(printf '%s\n' "$released" "$version" | sort -V | tail -1)
  if [ "$newest" != "$version" ] || grep -Fxq "$version" <<<"$released"; then
    die "$version is not newer than the released $newest; raise the version in package.blood, commit and push"
  fi
fi

"$BLOOD" check
"$BLOOD" test

rm -rf dist
app=dist/Folio.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
"$BLOOD" build --release -o "$app/Contents/MacOS/folio"
cp packaging/Info.plist "$app/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$version" "$app/Contents/Info.plist"
cp assets/AppIcon.icns "$app/Contents/Resources/"
cp scripts/folio-update "$app/Contents/Resources/"
codesign --force --sign - "$app"

# Check what users will get: the app as unpacked from the zip.
zip="Folio-$version.zip"
ditto -c -k --norsrc --noextattr --noacl --keepParent "$app" "dist/$zip"
ditto -x -k "dist/$zip" dist/unpacked
codesign --verify --deep --strict dist/unpacked/Folio.app
(cd dist && shasum -a 256 "$zip" >"$zip.sha256")

if [ -n "$dry" ]; then echo "dry run: dist/$zip is ready, nothing published"; exit; fi

require_clean_main
# With files attached, gh uploads to a draft first, then publishes and creates the tag.
gh release create "$tag" -R mifwar/folio --target "$(git rev-parse HEAD)" --title "Folio $version" --generate-notes \
  "dist/$zip" "dist/$zip.sha256" scripts/folio-update
