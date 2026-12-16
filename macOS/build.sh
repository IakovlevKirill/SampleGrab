#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$PWD/build/macOS-arm64"
cache="$PWD/build/packages/macOS"
bundle="$dest/SampleGrab.app"
flags=(-O)
if [[ ${1:-} == --test ]]; then
    bundle="$dest/Test.app"
    flags+=(-D TEST)
fi
contents="$bundle/Contents"
mkdir -p "$cache" "$contents"/{MacOS,Helpers,Resources}
fetch() {
    local file="$cache/$1"
    if [[ ! -f "$file" ]]; then
        curl --fail --location --retry 2 --output "$file.part" "$3"
        mv "$file.part" "$file"
    fi
    if [[ $(shasum -a 256 "$file" | cut -d' ' -f1) != "$2" ]]; then
        echo "SHA-256 mismatch: $file" >&2
        exit 1
    fi
}
fetch yt-dlp_macos 1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619 \
    https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp_macos
fetch deno.zip 09a92f9c78ae8f6215631156dd5585f038aa81f9e20d185d6f8a7dcfe925e17f \
    https://github.com/denoland/deno/releases/download/v2.9.9/deno-aarch64-apple-darwin.zip
fetch ffmpeg.whl 113f7c0b6ea4bbc67005ddb0d8b63ed27a35b01c13c79ea9c459442f627aa4f3 \
    https://files.pythonhosted.org/packages/dc/4d/6dd3d55215c69761ffcdd5042ac761cc8b70f2777f363e0e7850336523d0/imageio_ffmpeg-0.8.2-py3-none-macosx_12_0_arm64.whl
cp "$cache/yt-dlp_macos" "$contents/Helpers/yt-dlp"
unzip -p "$cache/deno.zip" deno > "$contents/Helpers/deno"
unzip -p "$cache/ffmpeg.whl" imageio_ffmpeg/binaries/ffmpeg-macos-aarch64-v9.0 > "$contents/Helpers/ffmpeg"
chmod +x "$contents"/Helpers/*
cp macOS/Info.plist "$contents/"
cp src/Signal.png macOS/SampleGrab.icns "src/Neon Loop.wav" LICENSE THIRD_PARTY.md "$contents/Resources/"
swiftc -target arm64-apple-macosx13.0 -module-cache-path "$PWD/build/cache" \
    "${flags[@]}" macOS/*.swift -o "$contents/MacOS/SampleGrab"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
if [[ ${1:-} == --test ]]; then
    cd "$dest"
    "$contents/MacOS/SampleGrab" -AppleLanguages '(ru)'
    "$contents/MacOS/SampleGrab" -AppleLanguages '(en)'
else
    version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' macOS/Info.plist)
    ditto -c -k --norsrc --noextattr --keepParent "$bundle" "build/SampleGrab-$version-macOS-arm64.zip"
fi
