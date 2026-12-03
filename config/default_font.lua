-- Derived from FelixKratz/dotfiles (GPL-3.0-only).
-- Copyright (C) Felix Kratz.
-- Copyright (C) 2026 MRK (modifications).
-- SPDX-License-Identifier: GPL-3.0-only

-- JBWenKaiMonoNFM 自制字体
return {
    text = "JBWenKaiMonoNFM",       -- 文本字体
    numbers = "JBWenKaiMonoNFM",    -- 数字字体

    -- 自制字体目前只发布 Medium 字重，统一映射以避免回退到系统字体
    style_map = {
        ["Regular"] = "Medium",
        ["Semibold"] = "Medium",
        ["Bold"] = "Medium",
        ["Heavy"] = "Medium",
        ["Black"] = "Medium",
    }
}
