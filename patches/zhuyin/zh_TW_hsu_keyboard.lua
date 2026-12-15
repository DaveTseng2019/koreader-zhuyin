-- Zhuyin keyboard, Hsu layout (letter keys). Follows zh_CN_keyboard.lua of KOReader (AGPL-3.0).

local common = require("zhuyin/common")
local data = require("zhuyin/data")

local code_map = common.convert(data, common.HSU_CODES)
local setup = common.setup {
    code_map = code_map,
    key_map = common.hsuKeyMap(),
    setting_name = "keyboard_zhuyin_hsu_settings",
    wrap_flag = "_zy_hsu_wrapped",
}

-- Start with the english keyboard layout (dofile gives a fresh copy).
local zy_keyboard = dofile("frontend/ui/data/keyboardlayouts/en_keyboard.lua")

-- Same punctuation changes as zh_CN_keyboard.lua
zy_keyboard.keys[4][3][2].alt_label = nil
zy_keyboard.keys[4][3][1].alt_label = nil
zy_keyboard.keys[3][10][2] = {
    "，",
    north = "；",
    alt_label = "；",
    northeast = "（",
    northwest = "“",
    east = "《",
    west = "？",
    south = ",",
    southeast = "【",
    southwest = "「",
    "{",
    "[",
    ";"
}

zy_keyboard.keys[5][3][2] = {
    "。",
    north = "：",
    alt_label = "：",
    northeast = "）",
    northwest = "”",
    east = "…",
    west = "！",
    south = ".",
    southeast = "】",
    southwest = "」",
    "}",
    "]",
    ":"
}
zy_keyboard.keys[1][2][3] = { alt_label = "「", north = "「", "‘" }
zy_keyboard.keys[1][3][3] = { alt_label = "」", north = "」", "’" }
zy_keyboard.keys[1][1][4] = { alt_label = "!", north = "!", "！" }
zy_keyboard.keys[2][1][4] = { alt_label = "?", north = "?", "？" }
zy_keyboard.keys[1][2][4] = "、"
zy_keyboard.keys[2][2][4] = "——"
zy_keyboard.keys[1][4][3] = { alt_label = "『", north = "『", "“" }
zy_keyboard.keys[1][5][3] = { alt_label = "』", north = "』", "”" }
zy_keyboard.keys[1][4][4] = { alt_label = "¥", north = "¥", "_" }
zy_keyboard.keys[3][3][4] = "（"
zy_keyboard.keys[3][4][4] = "）"
zy_keyboard.keys[4][4][3] = "《"
zy_keyboard.keys[4][5][3] = "》"

-- Show the Hsu Zhuyin on the lower-case letter keys.
local hints = {
    a = "ㄘㄟ", b = "ㄅ", c = "ㄒㄕ", d = "ㄉˊ", e = "ㄧㄝ", f = "ㄈˇ",
    g = "ㄍㄜ", h = "ㄏㄛ", i = "ㄞ", j = "ㄐㄓˋ", k = "ㄎㄤ", l = "ㄌㄥㄦ",
    m = "ㄇㄢ", n = "ㄋㄣ", o = "ㄡ", p = "ㄆ", r = "ㄖ", s = "ㄙ˙",
    t = "ㄊ", u = "ㄩ", v = "ㄑㄔ", w = "ㄠ", x = "ㄨ", y = "ㄚ", z = "ㄗ",
}
for _r, row in ipairs(zy_keyboard.keys) do
    for _c, key in ipairs(row) do
        local spec = key[2]
        local letter = type(spec) == "table" and spec[1] or spec
        local hint = type(letter) == "string" and hints[letter]
        if hint then
            -- Copy the spec first: do not change a table that other keys may share.
            local copy = {}
            if type(spec) == "table" then
                for field, value in pairs(spec) do
                    copy[field] = value
                end
            else
                copy[1] = spec
            end
            copy.alt_label = hint
            key[2] = copy
        end
    end
end

zy_keyboard.wrapInputBox = setup.wrapInputBox
zy_keyboard.genMenuItems = setup.genMenuItems
zy_keyboard.keys[5][4].label = "空格"
return zy_keyboard
