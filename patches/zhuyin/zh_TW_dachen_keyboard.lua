-- Zhuyin keyboard, Dachen layout. Eleven keys in the first row, like a standard Zhuyin keyboard.
-- Layers: 1 and 2 = Zhuyin (no shift), 3 and 4 = symbols (SYM key).

local common = require("zhuyin/common")
local data = require("zhuyin/data")

local code_map = common.convert(data, common.DACHEN_CODES)
local setup = common.setup {
    code_map = code_map,
    key_map = common.dachenKeyMap(),
    setting_name = "keyboard_zhuyin_dachen_settings",
    wrap_flag = "_zy_dachen_wrapped",
}

-- One key: Zhuyin in layers 1 and 2, symbol in layers 3 and 4.
local function k(zy, sym)
    return { zy, zy, sym, sym }
end

-- Comma and period keys: same tables as zh_CN_keyboard.lua of KOReader.
local comma = {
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
local period = {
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

return {
    min_layer = 1,
    max_layer = 4,
    shiftmode_keys = {},
    symbolmode_keys = { ["⌥"] = true },
    utf8mode_keys = { ["🌐"] = true },
    keys = {
        -- First row (11 keys)
        {
            k("ㄅ", "1"), k("ㄉ", "2"), k("ˇ", "3"), k("ˋ", "4"), k("ㄓ", "5"), k("ˊ", "6"),
            k("˙", "7"), k("ㄚ", "8"), k("ㄞ", "9"), k("ㄢ", "0"), k("ㄦ", "、"),
        },
        -- Second row (10 keys)
        {
            k("ㄆ", "！"), k("ㄊ", "？"), k("ㄍ", "："), k("ㄐ", "；"), k("ㄔ", "「"),
            k("ㄗ", "」"), k("ㄧ", "『"), k("ㄛ", "』"), k("ㄟ", "（"), k("ㄣ", "）"),
        },
        -- Third row (10 keys)
        {
            k("ㄇ", "@"), k("ㄋ", "#"), k("ㄎ", "%"), k("ㄑ", "&"), k("ㄕ", "*"),
            k("ㄘ", "+"), k("ㄨ", "-"), k("ㄜ", "="), k("ㄠ", "/"), k("ㄤ", "~"),
        },
        -- Fourth row (10 keys and Backspace)
        {
            k("ㄈ", "…"), k("ㄌ", "——"), k("ㄏ", "《"), k("ㄒ", "》"), k("ㄖ", "〈"),
            k("ㄙ", "〉"), k("ㄩ", "·"), k("ㄝ", "$"), k("ㄡ", "_"), k("ㄥ", "\\"),
            { label = "\238\157\173", width = 1.0, }, -- Backspace (same glyph as en_keyboard)
        },
        -- Fifth row
        {
            { label = "⌥", width = 1.5, bold = true, alt_label = "SYM", }, -- SYM key
            { label = "🌐", }, -- Globe key
            { comma, comma, comma, comma, },
            { label = "空格", " ", " ", " ", " ", width = 3.0, }, -- Spacebar
            { period, period, period, period, },
            { label = "←", }, -- Arrow left
            { label = "→", }, -- Arrow right
            { label = "⮠", "\n", "\n", "\n", "\n", width = 1.5, }, -- Enter
        },
    },
    wrapInputBox = setup.wrapInputBox,
    genMenuItems = setup.genMenuItems,
}
