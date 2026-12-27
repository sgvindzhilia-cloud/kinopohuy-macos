#!/bin/bash
# Builds Setria for the iPhone and packs it, unsigned, as Setria.ipa: AltStore or Sideloadly signs it with your own
# Apple ID when installing. Needs Xcode 26. Usage: ./build-phone.sh
set -euo pipefail
cd "$(dirname "$0")"

DERIVED=${DERIVED:-$HOME/Library/Developer/Setria-phone}

echo "Building…"
xcodebuild -project VideoLib.xcodeproj -scheme SetriaPhone -configuration Release \
  -destination "generic/platform=iOS" -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
  -skipMacroValidation -skipPackagePluginValidation build > "$DERIVED.log" 2>&1 \
  || { grep -E "error:" "$DERIVED.log" | sort -u | head -60; tail -5 "$DERIVED.log"; exit 1; }

rm -rf "$DERIVED/pack" Setria.ipa
mkdir -p "$DERIVED/pack/Payload"
cp -R "$DERIVED/Build/Products/Release-iphoneos/Setria.app" "$DERIVED/pack/Payload/"
(cd "$DERIVED/pack" && zip -qry Setria.ipa Payload)
mv "$DERIVED/pack/Setria.ipa" .
echo "Ready: $(pwd)/Setria.ipa"
