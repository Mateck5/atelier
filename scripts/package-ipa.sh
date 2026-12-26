#!/bin/sh
# Packages Trial.app as an .ipa for SideStore, which reads the entitlements from this ad-hoc signature before re-signing.
set -eu
app="$1"; out="$2"; widget="$app/PlugIns/TrialWidget.appex"
codesign --force --sign - --entitlements Widget/Widget.entitlements "$widget"
codesign --force --sign - --entitlements App/App.entitlements "$app"
for item in "$widget" "$app"; do
  codesign -d --entitlements - --xml "$item" 2>/dev/null | grep -q "group.app.atelier.closet" || { echo "Missing app group in $item"; exit 1; }
done
work=$(mktemp -d); mkdir "$work/Payload"; cp -R "$app" "$work/Payload/"
(cd "$work" && zip -qry Trial.ipa Payload); mv "$work/Trial.ipa" "$out"; ls -lh "$out"
