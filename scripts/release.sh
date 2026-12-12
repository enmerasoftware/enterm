#!/bin/zsh
# Ships the version in Resources/Info.plist from start to finish, so no build is left lying in build/:
# tests, push, the signed and notarized DMG, the GitHub release with its appcast, the Homebrew cask,
# the copy in /Applications, the website, and the old builds swept away.
# Usage: scripts/release.sh
# Before: raise the version (Resources/Info.plist, Sources/EntermCore/Version.swift), move the changelog's
# Unreleased entries under "## [<version>] - <date>", and commit. The release notes are that section.
set -e
root=${0:A:h:h}
cd "$root"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
repo=enmerasoftware/enterm
tap=enmerasoftware/homebrew-tap
installed=/Applications/Enterm.app

version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
tag="v$version"
commit=$(git rev-parse --short HEAD)
[[ "$(git branch --show-current)" == "main" ]] || { echo "Sürüm yalnız main dalından çıkar." >&2; exit 1; }
[[ -z "$(git status --porcelain)" ]] || { echo "Commit edilmemiş değişiklik var." >&2; exit 1; }
grep -q "current = \"$version\"" Sources/EntermCore/Version.swift || { echo "Version.swift $version değil." >&2; exit 1; }
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
  echo "$tag zaten yayında; sürüm numarasını artırın." >&2
  exit 1
fi
# The release notes: this version's section of the changelog, without its heading.
notes=$(awk -v head="## [$version]" 'index($0, head) == 1 { on = 1; next } on && /^## \[/ { exit } on' CHANGELOG.md)
[[ -n "${notes//[[:space:]]/}" ]] || { echo "CHANGELOG.md içinde [$version] bölümü yok ya da boş." >&2; exit 1; }

swift test --filter EntermCoreTests
python3 scripts/strings.py --check
node --test relay/server.test.mjs >/dev/null
node --test site/server.test.mjs >/dev/null

# The release is tagged on this commit, so GitHub has to have it.
git push origin main

dmg=$(scripts/distribute.sh | tail -1)
[[ -f "$dmg" ]] || { echo "DMG çıkmadı." >&2; exit 1; }
scripts/publish.sh "$dmg" "$notes"

# The cask in the tap follows the release.
scripts/cask.sh "$dmg" >/dev/null
work=$(mktemp -d)
gh repo clone "$tap" "$work/tap" -- --quiet --depth 1
cp packaging/homebrew/enterm.rb "$work/tap/Casks/enterm.rb"
if [[ -n "$(git -C "$work/tap" status --porcelain)" ]]; then
  git -C "$work/tap" commit --quiet -am "enterm $version"
  git -C "$work/tap" push --quiet
fi
rm -rf "$work"

# The copy this Mac runs. An open one is left alone: it finds the update itself and offers it on the top bar.
if pgrep -f "^$installed/Contents/MacOS/" >/dev/null; then
  echo "Enterm açık: güncellemeyi üst çubuktaki \"Sürüm $version Hazır\" düğmesi kurar."
else
  rm -rf "$installed"
  ditto "${dmg:h}/Enterm.app" "$installed"
  echo "$installed: $version"
fi

# The website shows the version and the changelog.
site/deploy.sh || echo "Site yüklenemedi; site/deploy.sh ile yeniden deneyin." >&2

# The DMG is on GitHub and the app is in Applications. Nothing a running program was started from is removed.
for folder in build/dist-*(N/) build/release-*(N/); do
  pgrep -f "^$root/$folder/" >/dev/null || rm -rf "$folder"
done
echo "https://github.com/$repo/releases/tag/$tag"
