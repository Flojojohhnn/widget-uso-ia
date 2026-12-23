#!/bin/bash
# Compila Uso IA para Mac (chip Apple e Intel en una sola app) y arma dist/UsoIA-Mac.dmg. Correr en una Mac con Xcode.
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release --product UsoIA --arch arm64 --arch x86_64
bin="$(swift build -c release --product UsoIA --arch arm64 --arch x86_64 --show-bin-path)/UsoIA"
rm -rf dist && mkdir -p "dist/dmg/Uso IA.app/Contents/MacOS" "dist/dmg/Uso IA.app/Contents/Resources"
app="dist/dmg/Uso IA.app"
cp "$bin" "$app/Contents/MacOS/UsoIA"; strip -x "$app/Contents/MacOS/UsoIA"
cp Recursos/Info.plist "$app/Contents/Info.plist"; cp Recursos/UsoIA.icns "$app/Contents/Resources/"
# Firma local (sin cuenta de desarrollador de Apple): deja a la app íntegra, pero macOS pide permiso la primera vez.
codesign --force --sign - --identifier io.github.flojojohhnn.uso-ia --options runtime "$app"
codesign --verify --deep --strict "$app"
lipo -archs "$app/Contents/MacOS/UsoIA"
ln -s /Applications dist/dmg/Applications
hdiutil create -volname "Uso IA" -srcfolder dist/dmg -fs HFS+ -format UDZO -ov -quiet dist/UsoIA-Mac.dmg
rm -rf dist/dmg
(cd dist && shasum -a 256 UsoIA-Mac.dmg | tee sha256.txt)
