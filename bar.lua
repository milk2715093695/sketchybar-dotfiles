-- Derived from FelixKratz/dotfiles (GPL-3.0-only).
-- Copyright (C) Felix Kratz.
-- Copyright (C) 2026 MRK (modifications).
-- SPDX-License-Identifier: GPL-3.0-only

-- 加载颜色
local colors = require("config.colors")
local settings = require("config.settings")

-- 刘海屏的 visibleFrame 从安全区下方开始，需要把 bar 上移相同高度
local function detect_notch_offset()
    local f = io.popen([[
        /usr/bin/osascript -l JavaScript -e \
        'ObjC.import("AppKit"); $.NSScreen.mainScreen.safeAreaInsets.top' 2>/dev/null
    ]])
    if not f then return 0 end

    local out = f:read("*a") or ""
    f:close()

    local n = tonumber(out:match("%d+"))
    return n and math.floor(n) or 0
end

local configured = settings.bar and settings.bar.notch_offset
if configured == nil then configured = "auto" end

local notch_offset
if configured == "auto" then
    notch_offset = detect_notch_offset()
else
    notch_offset = tonumber(configured) or 0
end

-- bar 配置
sbar.bar({
    color = colors.bar.bg,
    border_color = colors.bar.border,
    height = 35,
    y_offset = -notch_offset,
    -- margin = 0,
    -- corner_radius = 0,
    blur_radius = 20,
    padding_left = 5,
    padding_right = 5,
    -- hidden = "off",
    shadow = "on",
})
