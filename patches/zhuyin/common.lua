-- Shared code for the Zhuyin keyboards (Dachen and Hsu).
-- Loaded through package.preload["zhuyin/common"] in 2-zhuyin-keyboard.lua.
-- The input box wrapper follows zh_CN_keyboard.lua of KOReader (AGPL-3.0).

local IME = require("ui/data/keyboardlayouts/generic_ime")
local util = require("util")
local _ = require("gettext")

local M = {}

-- Key tables: Zhuyin symbol -> ASCII code.
-- generic_ime works on bytes, so every code must be plain ASCII.
-- First tone has no mark, so it has no entry.

-- Dachen (standard Zhuyin keyboard, number row on top).
M.DACHEN_CODES = {
    ["ㄅ"] = "1", ["ㄆ"] = "q", ["ㄇ"] = "a", ["ㄈ"] = "z",
    ["ㄉ"] = "2", ["ㄊ"] = "w", ["ㄋ"] = "s", ["ㄌ"] = "x",
    ["ㄍ"] = "e", ["ㄎ"] = "d", ["ㄏ"] = "c",
    ["ㄐ"] = "r", ["ㄑ"] = "f", ["ㄒ"] = "v",
    ["ㄓ"] = "5", ["ㄔ"] = "t", ["ㄕ"] = "g", ["ㄖ"] = "b",
    ["ㄗ"] = "y", ["ㄘ"] = "h", ["ㄙ"] = "n",
    ["ㄧ"] = "u", ["ㄨ"] = "j", ["ㄩ"] = "m",
    ["ㄚ"] = "8", ["ㄛ"] = "i", ["ㄜ"] = "k", ["ㄝ"] = ",",
    ["ㄞ"] = "9", ["ㄟ"] = "o", ["ㄠ"] = "l", ["ㄡ"] = ".",
    ["ㄢ"] = "0", ["ㄣ"] = "p", ["ㄤ"] = ";", ["ㄥ"] = "/",
    ["ㄦ"] = "-",
    ["ˊ"] = "6", ["ˇ"] = "3", ["ˋ"] = "4", ["˙"] = "7",
}

-- Hsu (letter keys only). Some letters mean two symbols;
-- the table maps every symbol to the letter that types it.
M.HSU_CODES = {
    ["ㄅ"] = "b", ["ㄆ"] = "p", ["ㄇ"] = "m", ["ㄈ"] = "f",
    ["ㄉ"] = "d", ["ㄊ"] = "t", ["ㄋ"] = "n", ["ㄌ"] = "l",
    ["ㄍ"] = "g", ["ㄎ"] = "k", ["ㄏ"] = "h",
    ["ㄐ"] = "j", ["ㄑ"] = "v", ["ㄒ"] = "c",
    ["ㄓ"] = "j", ["ㄔ"] = "v", ["ㄕ"] = "c", ["ㄖ"] = "r",
    ["ㄗ"] = "z", ["ㄘ"] = "a", ["ㄙ"] = "s",
    ["ㄧ"] = "e", ["ㄨ"] = "x", ["ㄩ"] = "u",
    ["ㄚ"] = "y", ["ㄛ"] = "h", ["ㄜ"] = "g", ["ㄝ"] = "e",
    ["ㄞ"] = "i", ["ㄟ"] = "a", ["ㄠ"] = "w", ["ㄡ"] = "o",
    ["ㄢ"] = "m", ["ㄣ"] = "n", ["ㄤ"] = "k", ["ㄥ"] = "l",
    ["ㄦ"] = "l",
    ["ˊ"] = "d", ["ˇ"] = "f", ["ˋ"] = "j", ["˙"] = "s",
}

-- Hsu does not use the letter q.
function M.hsuKeyMap()
    local key_map = {}
    for c in ("abcdefghijklmnopqrstuvwxyz"):gmatch(".") do
        if c ~= "q" then
            key_map[c] = c
        end
    end
    return key_map
end

-- Dachen key outputs the Zhuyin symbol itself.
function M.dachenKeyMap()
    local key_map = {}
    for symbol, code in pairs(M.DACHEN_CODES) do
        key_map[symbol] = code
    end
    return key_map
end

local function utf8chars(s)
    local t = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        t[#t + 1] = ch
    end
    return t
end

-- Turn the reading dictionary into a code_map for generic_ime.
-- Two readings can give the same code (for example ㄌ and ㄦ on Hsu "l").
-- Then the candidate lists are joined (readings in sorted order, no duplicates).
-- Returns code_map and a sorted list of collisions: { code = "l", readings = {"ㄌ", "ㄦ"} }.
function M.convert(data, symbol_to_code)
    local readings = {}
    for r in pairs(data) do
        readings[#readings + 1] = r
    end
    table.sort(readings)

    local code_map, owners, seen, collisions = {}, {}, {}, {}
    for _i, reading in ipairs(readings) do
        local parts = {}
        local ok = true
        for _j, ch in ipairs(utf8chars(reading)) do
            local c = symbol_to_code[ch]
            if not c then
                ok = false
                break
            end
            parts[#parts + 1] = c
        end
        if ok then
            local code = table.concat(parts)
            local list = code_map[code]
            if not list then
                list = {}
                code_map[code] = list
                owners[code] = {}
                seen[code] = {}
            end
            table.insert(owners[code], reading)
            local seen_code = seen[code]
            for _k, cand in ipairs(data[reading]) do
                if not seen_code[cand] then
                    seen_code[cand] = true
                    list[#list + 1] = cand
                end
            end
        end
    end

    -- The dictionary has "characters" that are Zhuyin symbols or tone marks themselves
    -- (for example reading "ㄐ" -> "ㄐ", reading "ˋ" -> "ˋ").
    -- On Hsu such a reading can have the same code as a real syllable (ㄐ = ㄓ = j).
    -- Move these symbol candidates behind the real characters (the order inside each group stays).
    local function is_symbol(cand)
        for _i, ch in ipairs(utf8chars(cand)) do
            if not symbol_to_code[ch] then
                return false
            end
        end
        return true
    end
    for code, list in pairs(code_map) do
        local real, symbols = {}, {}
        for _i, cand in ipairs(list) do
            if is_symbol(cand) then
                symbols[#symbols + 1] = cand
            else
                real[#real + 1] = cand
            end
        end
        for _i, cand in ipairs(symbols) do
            real[#real + 1] = cand
        end
        code_map[code] = real
    end

    for code, r in pairs(owners) do
        if #r > 1 then
            collisions[#collisions + 1] = { code = code, readings = r }
        end
    end
    table.sort(collisions, function(a, b) return a.code < b.code end)
    return code_map, collisions
end

-- Only one IME keeps state at a time (generic_ime has one shared stack).
-- When the input box is wrapped by a different keyboard, start with an empty stack.
local last_ime

-- Build the IME and the two functions a keyboard module exports.
-- opts.code_map, opts.key_map: for generic_ime.
-- opts.setting_name: name of the settings table in G_reader_settings.
-- opts.wrap_flag: field set on the input box while it is wrapped.
function M.setup(opts)
    local settings = G_reader_settings:readSetting(opts.setting_name, { show_candi = true })
    local ime = IME:new {
        code_map = opts.code_map,
        key_map = opts.key_map,
        partial_separators = { " " },
        show_candi_callback = function()
            return settings.show_candi
        end,
        switch_char = "→",
        switch_char_prev = "←",
    }
    local wrap_flag = opts.wrap_flag

    local genMenuItems = function(self)
        return {
            {
                text = _("Show character candidates"),
                checked_func = function()
                    return settings.show_candi
                end,
                callback = function()
                    settings.show_candi = not settings.show_candi
                    G_reader_settings:saveSetting(opts.setting_name, settings)
                end
            }
        }
    end

    local wrappedAddChars = function(inputbox, char)
        ime:wrappedAddChars(inputbox, char)
    end

    local wrappedRightChar = function(inputbox)
        if ime:hasCandidates() then
            ime:wrappedAddChars(inputbox, "→")
        else
            ime:separate(inputbox)
            inputbox.rightChar:raw_method_call()
        end
    end

    local wrappedLeftChar = function(inputbox)
        if ime:hasCandidates() then
            ime:wrappedAddChars(inputbox, "←")
        else
            ime:separate(inputbox)
            inputbox.leftChar:raw_method_call()
        end
    end

    local function separate(inputbox)
        ime:separate(inputbox)
    end

    local function wrappedDelChar(inputbox)
        ime:wrappedDelChar(inputbox)
    end

    local function clear_stack()
        ime:clear_stack()
    end

    local wrapInputBox = function(inputbox)
        if inputbox[wrap_flag] == nil then
            inputbox[wrap_flag] = true
            if last_ime ~= ime then
                ime:clear_stack()
                last_ime = ime
            end
            local wrappers = {}

            -- Wrap all of the navigation and non-single-character-input keys with
            -- a callback to finish (separate) the input status, but pass through to the
            -- original function.

            -- Delete text.
            table.insert(wrappers, util.wrapMethod(inputbox, "delChar", wrappedDelChar, nil))
            table.insert(wrappers, util.wrapMethod(inputbox, "delToStartOfLine", nil, clear_stack))
            table.insert(wrappers, util.wrapMethod(inputbox, "clear", nil, clear_stack))
            -- Navigation.
            table.insert(wrappers, util.wrapMethod(inputbox, "upLine", nil, separate))
            table.insert(wrappers, util.wrapMethod(inputbox, "downLine", nil, separate))
            -- Move to other input box.
            table.insert(wrappers, util.wrapMethod(inputbox, "unfocus", nil, separate))
            table.insert(wrappers, util.wrapMethod(inputbox, "onCloseKeyboard", nil, separate))
            -- Gestures to move cursor.
            table.insert(wrappers, util.wrapMethod(inputbox, "onTapTextBox", nil, separate))
            table.insert(wrappers, util.wrapMethod(inputbox, "onHoldTextBox", nil, separate))
            table.insert(wrappers, util.wrapMethod(inputbox, "onSwipeTextBox", nil, separate))

            table.insert(wrappers, util.wrapMethod(inputbox, "addChars", wrappedAddChars, nil))
            table.insert(wrappers, util.wrapMethod(inputbox, "leftChar", wrappedLeftChar, nil))
            table.insert(wrappers, util.wrapMethod(inputbox, "rightChar", wrappedRightChar, nil))

            return function()
                if inputbox[wrap_flag] then
                    for _i, wrapper in ipairs(wrappers) do
                        wrapper:revert()
                    end
                    inputbox[wrap_flag] = nil
                end
            end
        end
    end

    return {
        ime = ime,
        wrapInputBox = wrapInputBox,
        genMenuItems = genMenuItems,
    }
end

return M
