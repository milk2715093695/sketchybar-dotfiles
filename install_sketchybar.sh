#!/usr/bin/env bash
# Derived from FelixKratz/dotfiles (GPL-3.0-only).
# Copyright (C) Felix Kratz.
# Copyright (C) 2026 MRK (modifications).
# SPDX-License-Identifier: GPL-3.0-only

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

MERGED_FONT_ASSET="JBWenKaiMonoNFM-Medium.ttf"
MERGED_FONT_LICENSES="JetBrainsMono-OFL.txt LXGWWenKai-OFL.txt"
MERGED_FONT_URL="https://github.com/milk2715093695/font-merge/releases/latest/download"

GREEN='\033[32m'
RED='\033[31m'
RESET='\033[0m'

supports_color() {
    [ -z "${NO_COLOR:-}" ] && [ -t 1 ]
}

print_status() {
    local status="$1" item="$2"
    if supports_color; then
        local color="$GREEN"
        [ "$status" = "FAIL" ] && color="$RED"
        printf '%b[%s]%b   %s\n' "$color" "$status" "$RESET" "$item"
    else
        printf '[%s]   %s\n' "$status" "$item"
    fi
}

sync_icon_map() {
    local version tmp target
    version=$(brew list --cask --versions font-sketchybar-app-font 2>/dev/null | awk '{print $2}' || true)
    if [ -z "$version" ]; then
        echo "Warning: font-sketchybar-app-font not installed, keeping current icon map"
        return 0
    fi

    target="$SCRIPT_DIR/config/icon_map_generated.lua"
    tmp=$(mktemp)

    echo "Syncing icon map for sketchybar-app-font v$version"
    if ! curl -fSL --connect-timeout 10 \
        "https://github.com/kvndrsslr/sketchybar-app-font/releases/download/v${version}/icon_map.lua" \
        -o "$tmp"; then
        echo "Warning: icon map download failed, keeping existing map"
        rm -f "$tmp"
        return 0
    fi

    if command -v lua >/dev/null && ! lua -e "assert(loadfile('$tmp'))" 2>/dev/null; then
        echo "Warning: downloaded icon map is not valid Lua, keeping existing map"
        rm -f "$tmp"
        return 0
    fi

    {
        echo "-- sketchybar-app-font v${version}（由 install_sketchybar.sh 下载，请勿手改）"
        cat "$tmp"
    } > "$tmp.new"
    mv "$tmp.new" "$target"
    rm -f "$tmp"
    echo "icon map updated: $target"
    sketchybar --reload >/dev/null 2>&1 || true
}

font_sha256() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

install_merged_font() {
    local font_dir="$HOME/Library/Fonts"
    local target="$font_dir/$MERGED_FONT_ASSET"
    local sums expected_sha actual_sha tmp_dir license

    if ! sums="$(curl -fsSL "$MERGED_FONT_URL/SHA256SUMS" 2>/dev/null)"; then
        echo "Warning: 无法获取合并字体校验和，保留现有字体"
        return 0
    fi

    expected_sha="$(printf '%s\n' "$sums" | awk -v name="$MERGED_FONT_ASSET" '$2 == name { print $1; exit }')"
    if [ -z "$expected_sha" ]; then
        echo "Warning: 校验和列表中没有 $MERGED_FONT_ASSET，保留现有字体"
        return 0
    fi

    if [ -f "$target" ] && [ "$(font_sha256 "$target")" = "$expected_sha" ]; then
        echo "Merged font already up to date: $target"
        return 0
    fi

    tmp_dir="$(mktemp -d)"
    if ! curl -fsSL "$MERGED_FONT_URL/$MERGED_FONT_ASSET" -o "$tmp_dir/$MERGED_FONT_ASSET"; then
        echo "Warning: 下载合并字体失败，保留现有字体"
        rm -rf "$tmp_dir"
        return 0
    fi

    actual_sha="$(font_sha256 "$tmp_dir/$MERGED_FONT_ASSET")"
    if [ "$actual_sha" != "$expected_sha" ]; then
        echo "Error: 合并字体校验失败：期望 $expected_sha，实际 $actual_sha"
        rm -rf "$tmp_dir"
        return 1
    fi

    mkdir -p "$font_dir"
    for license in $MERGED_FONT_LICENSES; do
        curl -fsSL "$MERGED_FONT_URL/$license" -o "$tmp_dir/$license" 2>/dev/null ||
            echo "Warning: 下载 $license 失败，请自行保留许可文件"
    done

    mv -f "$tmp_dir/$MERGED_FONT_ASSET" "$target"
    chmod 644 "$target"
    for license in $MERGED_FONT_LICENSES; do
        if [ -f "$tmp_dir/$license" ]; then
            mv -f "$tmp_dir/$license" "$font_dir/$license"
            chmod 644 "$font_dir/$license"
        fi
    done
    rm -rf "$tmp_dir"

    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null 2>&1 || true
    fi

    echo "Merged font updated: $target"
}

case "${1:-}" in
    --icons-only)
        sync_icon_map
        exit 0
        ;;
    "") ;;
    *)
        echo "Usage: $0 [--icons-only]"
        exit 1
        ;;
esac

echo "Installing Dependencies"

# Packages
brew install lua
brew install switchaudio-osx
brew install nowplaying-cli

brew tap FelixKratz/formulae
brew install sketchybar

# Fonts
install_merged_font
brew install --cask font-sketchybar-app-font

# icon_map：生成物优先，仓库内置 fallback 快照兜底
sync_icon_map

# SbarLua
SBARLUA_DIR="/tmp/SbarLua"
SBARLUA_SO="$HOME/.local/share/sketchybar_lua/sketchybar.so"

if [ -f "$SBARLUA_SO" ]; then
    if [ -d "$SBARLUA_DIR" ]; then
        git -C "$SBARLUA_DIR" fetch origin 2>/dev/null
    else
        git clone --depth 1 https://github.com/FelixKratz/SbarLua.git "$SBARLUA_DIR"
    fi
    if ! git -C "$SBARLUA_DIR" diff --quiet HEAD..origin/main; then
        echo "SbarLua: update available, rebuilding..."
        git -C "$SBARLUA_DIR" pull origin main && make -C "$SBARLUA_DIR" install
    else
        echo "SbarLua: already up to date, skip"
    fi
else
    rm -rf "$SBARLUA_DIR"
    git clone https://github.com/FelixKratz/SbarLua.git "$SBARLUA_DIR"
    make -C "$SBARLUA_DIR" install
fi

# Build helpers (soft failure — bar skips affected widgets at runtime)
echo "Building helper binaries..."
make -C "$SCRIPT_DIR/helpers" || echo "Warning: helper build failed (check Xcode CLI tools)"

# Verification
echo ""
echo "Verification:"
brew list lua &>/dev/null && print_status "OK" "lua" || print_status "FAIL" "lua"
brew list switchaudio-osx &>/dev/null && print_status "OK" "switchaudio-osx" || print_status "FAIL" "switchaudio-osx"
brew list nowplaying-cli &>/dev/null && print_status "OK" "nowplaying-cli" || print_status "FAIL" "nowplaying-cli"
brew list sketchybar &>/dev/null && print_status "OK" "sketchybar" || print_status "FAIL" "sketchybar"
[ -f "$HOME/Library/Fonts/$MERGED_FONT_ASSET" ] && print_status "OK" "$MERGED_FONT_ASSET" || print_status "FAIL" "$MERGED_FONT_ASSET"
brew list --cask font-sketchybar-app-font &>/dev/null && print_status "OK" "font-sketchybar-app-font" || print_status "FAIL" "font-sketchybar-app-font"
if [ -f "$SCRIPT_DIR/config/icon_map_generated.lua" ] || [ -f "$SCRIPT_DIR/config/icon_map_fallback.lua" ]; then
    print_status "OK" "icon_map (generated/fallback)"
else
    print_status "FAIL" "icon_map (generated/fallback)"
fi
[ -f "$SBARLUA_SO" ] && print_status "OK" "SbarLua" || print_status "FAIL" "SbarLua"
[ -f "$SCRIPT_DIR/helpers/menus/bin/menus" ] && print_status "OK" "menus" || print_status "FAIL" "menus"
[ -f "$SCRIPT_DIR/helpers/event_providers/cpu_load/bin/cpu_load" ] && print_status "OK" "cpu_load" || print_status "FAIL" "cpu_load"
[ -f "$SCRIPT_DIR/helpers/event_providers/network_load/bin/network_load" ] && print_status "OK" "network_load" || print_status "FAIL" "network_load"
