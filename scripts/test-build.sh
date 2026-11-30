#!/bin/sh
set -eu

app=${1:?Usage: test-build.sh <app-path> <configuration>}
configuration=${2:?Missing build configuration}
project=$(pwd -P)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT HUP INT TERM

# Exercise the installed executable while hiding the developer build tree.
# This catches Bundle.module accidentally falling back to an absolute .build path.
build_path=$(printf '%s' "$project/.build" | sed 's/\\/\\\\/g; s/"/\\"/g')
sandbox-exec -p "(version 1) (allow default) (deny file-read* (subpath \"$build_path\"))" \
    "$app/Contents/MacOS/Shade" --verify-resource-bundles

# Exercise the CLT overlay with planned source paths outside the usual checkout.
mkdir -p "$scratch/overlay-fixture/Edited Sources"
fixture=$(cd "$scratch/overlay-fixture" && pwd -P)
sources="$fixture/Edited Sources"
cat >"$fixture/Package.swift" <<'EOF'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "OverlayFixture",
    targets: [.target(name: "KeyboardShortcuts", path: "Edited Sources")]
)
EOF
cat >"$sources/Recorder.swift" <<'EOF'
import SwiftUI
#Preview {
    Text("Recorder")
}
EOF
cat >"$sources/ViewModifiers.swift" <<'EOF'
import SwiftUI
struct Fixture {
    @State var enabled = false
}
EOF
products=$(swift build --package-path "$fixture" --build-system native -c "$configuration" --show-bin-path)
swift build --package-path "$fixture" --build-system native -c "$configuration" --print-manifest-job-graph >/dev/null
overlay=$(swift scripts/prepare-build-overlay.swift "$products" "$scratch/overlays" --command-line-tools)
recorder=$(plutil -extract roots.1.name raw -o - "$overlay")
modifiers=$(plutil -extract roots.2.name raw -o - "$overlay")
if [ "$recorder" != "$sources/Recorder.swift" ] || [ "$modifiers" != "$sources/ViewModifiers.swift" ]; then
    echo 'error: CLT overlay did not use the planned KeyboardShortcuts source paths' >&2
    exit 1
fi

mkdir -p "$scratch/tools" "$scratch/products"
cp Tests/BuildFixtures/tool.sh "$scratch/tools/tool"
chmod +x "$scratch/tools/tool"
for tool in swift cp plutil codesign; do
    ln -s tool "$scratch/tools/$tool"
done
cp "$app/Contents/MacOS/Shade" "$scratch/products/Shade"
cp -R "$app/Contents/Resources/KeyboardShortcuts_KeyboardShortcuts.bundle" "$scratch/products/"

# Stub compilation only; use the real Makefile recipe, copy/plutil and signing.
# The app under test always lives inside this fixture's temporary directory.
for failure in cp plutil codesign; do
    if env PATH="$scratch/tools:$PATH" SHADE_TEST_PRODUCTS="$scratch/products" \
        SHADE_TEST_FAIL_TOOL="$failure" \
        make --no-print-directory build CONFIG="$configuration" \
        APP_DIR="$scratch/Failure.app" >"$scratch/failure.log" 2>&1; then
        echo "error: make build accepted a failed $failure command" >&2
        exit 1
    fi
    if ! grep -q "injected $failure failure" "$scratch/failure.log"; then
        cat "$scratch/failure.log" >&2
        echo "error: fixture did not reach $failure" >&2
        exit 1
    fi
done

mv "$scratch/products/KeyboardShortcuts_KeyboardShortcuts.bundle" "$scratch/removed.bundle"
if env PATH="$scratch/tools:$PATH" SHADE_TEST_PRODUCTS="$scratch/products" \
    make --no-print-directory build CONFIG="$configuration" \
    APP_DIR="$scratch/Missing.app" >"$scratch/failure.log" 2>&1; then
    echo 'error: make build accepted a missing resource bundle' >&2
    exit 1
fi

cp -R "$app" "$scratch/Incomplete.app"
mv "$scratch/Incomplete.app/Contents/Resources/KeyboardShortcuts_KeyboardShortcuts.bundle" \
    "$scratch/incomplete-resources.bundle"
if sh scripts/verify-bundle.sh "$scratch/Incomplete.app" >"$scratch/verify.log" 2>&1; then
    echo 'error: bundle verification accepted missing resources' >&2
    exit 1
fi

cp -R "$app" "$scratch/Unsigned.app"
codesign --remove-signature "$scratch/Unsigned.app"
if sh scripts/verify-bundle.sh "$scratch/Unsigned.app" >"$scratch/verify.log" 2>&1; then
    echo 'error: bundle verification accepted a missing signature' >&2
    exit 1
fi

echo '✓ packaging regression checks passed'
