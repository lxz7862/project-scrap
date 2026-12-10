#!/usr/bin/env sh
set -eu

cd "$(dirname "$0")/.."
if [ -z "${GODOT_BIN:-}" ] && [ -x .local/Godot.app/Contents/MacOS/Godot ]; then
	GODOT_BIN="$PWD/.local/Godot.app/Contents/MacOS/Godot"
fi
godot_bin="${GODOT_BIN:-godot}"
build_dir="${SCRAP_BUILD_DIR:-build}"
mkdir -p "$build_dir/windows" "$build_dir/linux" "$build_dir/macos"
"$godot_bin" --headless --path . --editor --import

export_target() {
	"$godot_bin" --headless --path . --export-release "$1" "$2"
	mkdir -p "$3/licenses"
	cp docs/licenses/Godot-*.txt "$3/licenses/"
	cp assets/ui/OFL.txt "$3/licenses/Noto-Sans-KR-OFL.txt"
	cp assets/effects/pixelfx/LICENSE.txt "$3/licenses/PixelFx-LICENSE.txt"
}

case "${1:-all}" in
	windows) export_target Windows "$build_dir/windows/PROJECT-SCRAP.exe" "$build_dir/windows" ;;
	linux) export_target Linux "$build_dir/linux/PROJECT-SCRAP.x86_64" "$build_dir/linux" ;;
	macos) export_target macOS "$build_dir/macos/PROJECT-SCRAP.app" "$build_dir/macos" ;;
	all)
		export_target Windows "$build_dir/windows/PROJECT-SCRAP.exe" "$build_dir/windows"
		export_target Linux "$build_dir/linux/PROJECT-SCRAP.x86_64" "$build_dir/linux"
		export_target macOS "$build_dir/macos/PROJECT-SCRAP.app" "$build_dir/macos"
		;;
	*) printf '%s\n' 'Usage: tools/build.sh [all|windows|linux|macos]' >&2; exit 2 ;;
esac
