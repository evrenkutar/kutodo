#!/bin/sh
# Compare an archived app with the checkout used to build it (macOS).
set -eu
if [ "$#" -ne 1 ]; then
  echo 'Usage: sh scripts/check_ios_resources.sh KuToDo.app' >&2
  exit 2
fi
app=$1
source_dir=$(dirname "$0")/../ios/KuToDo
for file in Nunito.ttf Nunito-OFL.txt; do
  cmp "$source_dir/Fonts/$file" "$app/$file"
done

# Xcode can compile XML plists to binary. Compare the decoded declarations.
expected=$(plutil -convert xml1 -o - -- "$source_dir/PrivacyInfo.xcprivacy")
actual=$(plutil -convert xml1 -o - -- "$app/PrivacyInfo.xcprivacy")
if [ "$actual" != "$expected" ]; then
  echo 'Bundled privacy manifest differs from the reviewed source' >&2
  exit 1
fi
echo 'OK bundled Nunito font, OFL and privacy manifest'
