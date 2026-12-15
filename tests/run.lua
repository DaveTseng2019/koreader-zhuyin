-- Unit tests for the Zhuyin keyboards. Run with LuaJIT:
--   KOREADER_FRONTEND=<koreader>/frontend luajit tests/run.lua
-- KOREADER_FRONTEND must hold KOReader v2026.07.1 (the real generic_ime.lua and en_keyboard.lua are loaded).
-- KOReader modules that need a device (logger, util, ffi/utf8proc, gettext, G_reader_settings)
-- are replaced by small stand-ins below.

local FRONTEND = os.getenv("KOREADER_FRONTEND")
if not FRONTEND then
    io.stderr:write("Set KOREADER_FRONTEND to the frontend folder of KOReader v2026.07.1.\n")
    os.exit(2)
end
local REPO = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local PATCHES = REPO .. "/patches"

package.path = FRONTEND .. "/?.lua;" .. package.path

-- dofile("frontend/...") in KOReader code is relative to the KOReader folder.
local real_dofile = dofile
dofile = function(path)
    if path:sub(1, 9) == "frontend/" then
        path = FRONTEND .. "/" .. path:sub(10)
    end
    return real_dofile(path)
end

----------------------------------------------------------------------
-- Stand-ins for KOReader modules
----------------------------------------------------------------------
local noop = function() end
package.preload["logger"] = function()
    return { dbg = noop, info = noop, warn = noop, err = noop }
end
package.preload["ffi/utf8proc"] = function()
    return { uppercase_dumb = string.upper }
end
package.preload["gettext"] = function()
    return function(s) return s end
end

local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"
package.preload["util"] = function()
    local util = {}
    function util.splitToChars(text)
        local t = {}
        if text ~= nil then
            for ch in text:gmatch(UTF8) do t[#t + 1] = ch end
        end
        return t
    end
    function util.arrayContains(t, v, cb)
        cb = cb or function(a, b) return a == b end
        for k, x in ipairs(t) do
            if cb(x, v) then return k end
        end
        return false
    end
    -- Same behaviour as util.wrapMethod in KOReader v2026.07.1.
    local WrappedFunction_mt = {
        __call = function(self, ...)
            if self.before_callback then
                self.before_callback(self.target_table, ...)
            end
            if self.func then
                return self.func(...)
            end
        end,
    }
    function util.wrapMethod(target_table, target_field_name, new_func, before_callback)
        local old_func = target_table[target_field_name]
        local wrapped = setmetatable({
            target_table = target_table,
            target_field_name = target_field_name,
            old_func = old_func,
            before_callback = before_callback,
            func = new_func or old_func,
            revert = function(self)
                if not self.reverted then
                    self.target_table[self.target_field_name] = self.old_func
                    self.reverted = true
                end
            end,
            raw_call = function(self, ...)
                if self.old_func then
                    return self.old_func(...)
                end
            end,
            raw_method_call = function(self, ...)
                return self:raw_call(self.target_table, ...)
            end,
        }, WrappedFunction_mt)
        target_table[target_field_name] = wrapped
        return wrapped
    end
    return util
end

local store = {}
G_reader_settings = {
    readSetting = function(self, name, default)
        if store[name] == nil then store[name] = default end
        return store[name]
    end,
    saveSetting = function(self, name, value) store[name] = value end,
}

----------------------------------------------------------------------
-- The code under test (loaded the way 2-zhuyin-keyboard.lua registers it)
----------------------------------------------------------------------
local KB = "ui/data/keyboardlayouts/"
local files = {
    ["zhuyin/common"] = "common.lua",
    ["zhuyin/data"] = "data.lua",
    [KB .. "zh_TW_dachen_keyboard"] = "zh_TW_dachen_keyboard.lua",
    [KB .. "zh_TW_hsu_keyboard"] = "zh_TW_hsu_keyboard.lua",
}
for name, file in pairs(files) do
    package.preload[name] = function()
        return real_dofile(PATCHES .. "/zhuyin/" .. file)
    end
end

local data = require("zhuyin/data")

-- Load a keyboard with a fresh IME (and fresh code_map) for every test case.
local function loadKeyboard(name)
    package.loaded["zhuyin/common"] = nil
    package.loaded[KB .. name] = nil
    return require(KB .. name)
end

local function lastChar(s)
    return s:match(UTF8 .. "$")
end

-- Fake input box: a text buffer with the methods that wrapInputBox wraps.
local function newBox()
    local box = { buf = "" }
    function box:addChars(s) self.buf = self.buf .. s end
    function box:delChar()
        local c = lastChar(self.buf)
        if c then self.buf = self.buf:sub(1, #self.buf - #c) end
    end
    for _, name in ipairs { "delToStartOfLine", "clear", "upLine", "downLine", "unfocus",
        "onCloseKeyboard", "onTapTextBox", "onHoldTextBox", "onSwipeTextBox", "leftChar", "rightChar" } do
        box[name] = function() end
    end
    return box
end

-- Press keys. "<BS>", "<RIGHT>", "<LEFT>" are special keys; everything else is a key output.
local function type_(kbname, keys)
    local kb = loadKeyboard(kbname)
    local box = newBox()
    kb.wrapInputBox(box)
    for _, k in ipairs(keys) do
        if k == "<BS>" then
            box:delChar()
        elseif k == "<RIGHT>" then
            box:rightChar()
        elseif k == "<LEFT>" then
            box:leftChar()
        else
            box:addChars(k)
        end
    end
    return box.buf
end

local function chars(s)
    local t = {}
    for ch in s:gmatch(UTF8) do t[#t + 1] = ch end
    return t
end

local function show(s)
    return "'" .. s .. "'"
end

local failed, passed = 0, 0
local function case(name, got, want)
    if got == want then
        passed = passed + 1
        print(("PASS  %s -> %s"):format(name, show(got)))
    else
        failed = failed + 1
        print(("FAIL  %s -> got %s, want %s"):format(name, show(got), show(tostring(want))))
    end
end

local D, H = "zh_TW_dachen_keyboard", "zh_TW_hsu_keyboard"
local function dachen(name, zy, want)
    local keys = chars(zy)
    keys[#keys + 1] = " "
    case("dachen " .. name, type_(D, keys), want)
end
local function hsu(name, letters, want)
    local keys = chars(letters)
    keys[#keys + 1] = " "
    case("hsu    " .. name, type_(H, keys), want)
end

-- Dachen
dachen("ㄋㄧˇ", "ㄋㄧˇ", "你")
dachen("ㄏㄠˇ", "ㄏㄠˇ", "好")
dachen("ㄋㄧˇㄏㄠˇ", "ㄋㄧˇㄏㄠˇ", "你好")
dachen("ㄓㄨㄥ (first candidate)", "ㄓㄨㄥ", data["ㄓㄨㄥ"][1])
dachen("ㄉㄜ˙ (first candidate)", "ㄉㄜ˙", data["ㄉㄜ˙"][1])
-- Hsu
hsu("n e f", "nef", "你")
hsu("h w f", "hwf", "好")
hsu("c e n -> ㄒㄧㄣ", "cen", data["ㄒㄧㄣ"][1])
hsu("j -> ㄓ", "j", data["ㄓ"][1])
hsu("c j -> ㄕˋ", "cj", data["ㄕˋ"][1])
hsu("g j -> ㄜˋ", "gj", data["ㄜˋ"][1])
hsu("d g s -> ㄉㄜ˙", "dgs", data["ㄉㄜ˙"][1])
-- Choosing a candidate: ㄋ ㄧ ˇ, then →, then space.
case("dachen ㄋㄧˇ → space (2nd candidate)",
    type_(D, { "ㄋ", "ㄧ", "ˇ", "<RIGHT>", " " }), data["ㄋㄧˇ"][2])
-- Backspace: ㄋ ㄧ <BS> ㄚ ˇ
case("dachen ㄋㄧ<BS>ㄚˇ (ㄋㄚˇ first candidate)",
    type_(D, { "ㄋ", "ㄧ", "<BS>", "ㄚ", "ˇ", " " }), data["ㄋㄚˇ"][1])
-- A key that is not in key_map goes straight to the text.
case("hsu    q (not a Hsu key)", type_(H, { "q" }), "q")

----------------------------------------------------------------------
-- Statistics
----------------------------------------------------------------------
print("")
local common = loadKeyboard(D) and require("zhuyin/common")
local function stats(name, codes)
    local code_map, collisions = common.convert(data, codes)
    local n = 0
    for _ in pairs(code_map) do n = n + 1 end
    print(("%s: %d codes, %d collisions"):format(name, n, #collisions))
    for i = 1, math.min(10, #collisions) do
        local c = collisions[i]
        print(("  %s <- %s"):format(c.code, table.concat(c.readings, " ")))
    end
end
local n_readings = 0
for _ in pairs(data) do n_readings = n_readings + 1 end
print(("readings in data.lua: %d"):format(n_readings))
stats("dachen", common.DACHEN_CODES)
stats("hsu", common.HSU_CODES)

print("")
print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
