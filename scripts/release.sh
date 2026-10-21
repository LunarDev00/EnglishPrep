#!/bin/zsh
# Собирает неподписанный .ipa текущей версии и публикует его в GitHub Releases.
#   scripts/release.sh            # релиз
#   scripts/release.sh --beta     # пре-релиз
#   scripts/release.sh --dry-run  # только собрать .ipa и показать текст релиза
set -euo pipefail
cd "$(dirname "$0")/.."
gh=~/.local/bin/gh
version=$(grep -m1 "MARKETING_VERSION" EnglishPrep.xcodeproj/project.pbxproj | sed -E 's/.*= ([^;]+);/\1/')
build=$(grep -m1 "CURRENT_PROJECT_VERSION" EnglishPrep.xcodeproj/project.pbxproj | sed -E 's/.*= ([^;]+);/\1/')
tag="v$version"
out=Releases/$version
ipa="$PWD/$out/EnglishPrep-$version.ipa"
rm -rf "$out" && mkdir -p "$out"

xcodebuild -project EnglishPrep.xcodeproj -scheme EnglishPrep -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath build/release \
    CODE_SIGNING_ALLOWED=NO -quiet build
mkdir -p "$out/Payload"
cp -R build/release/Build/Products/Release-iphoneos/EnglishPrep.app "$out/Payload/"
(cd "$out" && zip -qry "$ipa" Payload)

# Текст релиза — раздел текущей версии из CHANGELOG.md
awk -v v="## $version" '$0==v{f=1;next} /^## /{f=0} f' CHANGELOG.md > "$out/notes.md"
title="English Prep $version (сборка $build)"
echo "$title"; cat "$out/notes.md"; ls -lh "$ipa"

case "${1:-}" in
    --dry-run) exit 0 ;;
    --beta) "$gh" release create "$tag" "$ipa" --target "$(git rev-parse HEAD)" --title "$title" --notes-file "$out/notes.md" --prerelease ;;
    *) "$gh" release create "$tag" "$ipa" --target "$(git rev-parse HEAD)" --title "$title" --notes-file "$out/notes.md" ;;
esac
