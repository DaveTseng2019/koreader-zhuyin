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

local function chars(s)
    local t = {}
    for ch in s:gmatch(UTF8) do t[#t + 1] = ch end
    return t
end

-- Fake input box: a list of chars and a cursor, like InputText (charlist, charpos).
-- It has the methods that wrapInputBox wraps, and a fake text widget that puts
-- CPL chars of the same width on every line, like the real one does for CJK text.
local CPL, CW, LH = 20, 43, 56 -- chars per line, char width, line height (px)
local FRAME_X, FRAME_Y, MARGIN, BORDER, PADDING = 150, 447, 2, 3, 22
local OFFSET = MARGIN + BORDER + PADDING
local function newBox(cpl)
    cpl = cpl or CPL
    local box = {
        charlist = {}, charpos = 1, add_calls = 0, del_calls = 0, tap_calls = 0,
        margin = MARGIN, bordersize = BORDER, padding = PADDING,
        _frame_textwidget = { dimen = { x = FRAME_X, y = FRAME_Y } },
    }
    function box:addChars(s)
        self.add_calls = self.add_calls + 1
        local list = chars(s)
        for i = #list, 1, -1 do table.insert(self.charlist, self.charpos, list[i]) end
        self.charpos = self.charpos + #list
    end
    function box:delChar()
        self.del_calls = self.del_calls + 1
        if self.charpos > 1 then
            self.charpos = self.charpos - 1
            table.remove(self.charlist, self.charpos)
        end
    end
    function box:onTapTextBox(arg, ges)
        self.tap_calls = self.tap_calls + 1
        self.tap_ges = ges
        return "original"
    end
    function box:text() return table.concat(self.charlist) end
    for _, name in ipairs { "delToStartOfLine", "clear", "upLine", "downLine", "unfocus",
        "onCloseKeyboard", "onHoldTextBox", "onSwipeTextBox", "leftChar", "rightChar" } do
        box[name] = function() end
    end
    -- The input box of KOReader has a ScrollTextWidget; the layout is in the TextBoxWidget inside it.
    local inner = { use_xtext = true, line_height_px = LH }
    local function lineCount() return math.max(1, math.ceil(#box.charlist / cpl)) end
    function inner:getCharPosAtXY(x, y)
        local n = #box.charlist
        local ln = math.floor(y / LH) + 1
        if ln < 1 then return 1 end
        if ln > lineCount() then return n + 1 end
        local first, last = (ln - 1) * cpl + 1, math.min(n, ln * cpl)
        if x <= 0 then return first end
        local pos = first + math.floor(x / CW)
        if pos > last then return last + 1 end -- right of the line end
        return pos
    end
    function inner:_getXYForCharPos(pos)
        local ln = math.min(math.floor((pos - 1) / cpl) + 1, lineCount())
        return ((pos - 1) - (ln - 1) * cpl) * CW, (ln - 1) * LH, ln
    end
    box.text_widget = { text_widget = inner, getCharPosAtXY = function(_, x, y) return inner:getCharPosAtXY(x, y) end }
    return box
end

-- Gesture at the center of char pos / at a position in the text box.
local function gestureAtXY(x, y)
    return { pos = { x = FRAME_X + OFFSET + x, y = FRAME_Y + OFFSET + y } }
end
local function gestureAt(box, pos)
    local x, y = box.text_widget.text_widget:_getXYForCharPos(pos)
    return gestureAtXY(x + CW / 2, y + LH / 2)
end

-- New wrapped input box (fresh IME) for keyboard kbname.
-- filler: text that is in the box before the keyboard wraps it (cursor at the end).
local function newSession(kbname, cpl, filler)
    local kb = loadKeyboard(kbname)
    local box = newBox(cpl)
    if filler then
        box.charlist = chars(filler)
        box.charpos = #box.charlist + 1
    end
    kb.wrapInputBox(box)
    return box
end

-- Press keys. "<BS>", "<RIGHT>", "<LEFT>" are special keys; everything else is a key output.
local function press(box, keys)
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
end

local function type_(kbname, keys)
    local box = newSession(kbname)
    press(box, keys)
    return box:text()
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
-- Tap on a candidate
----------------------------------------------------------------------
-- Where is the hint "[...]"? Returns the position of "[", of "]" and whether "…" is shown.
local function hintOf(box)
    local last = box.charpos - 1
    if box.charlist[last] ~= "]" then return nil end
    for i = last - 1, math.max(1, last - 12), -1 do
        if box.charlist[i] == "[" then
            return i, last, box.charlist[last - 1] == "…"
        end
    end
end
local function tapAt(box, pos) return box:onTapTextBox(nil, gestureAt(box, pos)) end

local function dachenKeys(zy) return chars(zy) end
local function arrows(k)
    local t = {}
    for i = 1, k do t[i] = "<RIGHT>" end
    return t
end
local function concat(...)
    local t = {}
    for _, list in ipairs { ... } do
        for _, v in ipairs(list) do t[#t + 1] = v end
    end
    return t
end

-- Keys, then "pressed" arrows, then space (confirm), then follow keys, then space.
local function viaKeys(kbname, keys, presses, follow)
    local box = newSession(kbname)
    press(box, concat(keys, arrows(presses), { " " }, follow or {}))
    if follow then press(box, { " " }) end
    return box:text()
end
-- Keys, then a tap on the k-th shown candidate, then follow keys, then space.
local function viaTap(kbname, keys, k, follow)
    local box = newSession(kbname)
    press(box, keys)
    local first, last = hintOf(box)
    local handled = tapAt(box, first + k)
    press(box, follow or {})
    if follow then press(box, { " " }) end
    return box:text(), handled, box
end

local SYLLABLES = {
    { "dachen", D, dachenKeys("ㄋㄧˇ"), "ㄋㄧˇ" },
    { "hsu   ", H, chars("nef"), "ㄋㄧˇ" },
}
-- Tap on the 1st, 3rd and 5th candidate = press → k times, then space.
for _, s in ipairs(SYLLABLES) do
    for _, k in ipairs { 1, 3, 5 } do
        local want = viaKeys(s[2], s[3], k)
        local got, handled = viaTap(s[2], s[3], k)
        case(("%s tap candidate %d = %d x → + space"):format(s[1], k, k), got, want)
        case(("%s tap candidate %d returns true"):format(s[1], k), tostring(handled), "true")
    end
end
-- Exact value, independent of the key path: the k-th shown candidate is the (1+k)-th of the list.
case("dachen tap candidate 3 = 4th of ㄋㄧˇ", viaTap(D, dachenKeys("ㄋㄧˇ"), 3), data["ㄋㄧˇ"][4])
-- Continue typing after a tap: next syllable and result.
for _, s in ipairs(SYLLABLES) do
    local follow = s[2] == D and dachenKeys("ㄏㄠˇ") or chars("hwf")
    case(s[1] .. " tap candidate 2, then next syllable",
        (viaTap(s[2], s[3], 2, follow)), viaKeys(s[2], s[3], 2, follow))
end

-- Several syllables: only the last character changes.
local MULTI = {
    { "dachen", D, dachenKeys("ㄋㄧˇㄏㄠˇ") },
    { "hsu   ", H, chars("nefhwf") },
}
for _, s in ipairs(MULTI) do
    for _, k in ipairs { 1, 2 } do
        local got = viaTap(s[2], s[3], k)
        case(("%s two syllables, tap candidate %d"):format(s[1], k), got, viaKeys(s[2], s[3], k))
        case(("%s two syllables, tap candidate %d keeps the first character"):format(s[1], k),
            got:sub(1, #"你"), "你")
    end
end
case("dachen ㄋㄧˇㄏㄠˇ tap candidate 2 = 你 + 3rd of ㄏㄠˇ",
    (viaTap(D, dachenKeys("ㄋㄧˇㄏㄠˇ"), 2)), "你" .. data["ㄏㄠˇ"][3])

-- Fewer than 6 candidates: no "…". ㄏㄠˇ has 4 (3 shown), ㄊㄧㄝˇ has 6 (5 shown).
do
    local box = newSession(D)
    press(box, dachenKeys("ㄏㄠˇ"))
    local first, last, more = hintOf(box)
    case("dachen ㄏㄠˇ shows 3 candidates, no …", ("%d %s"):format(last - first - 1, tostring(more)), "3 false")
    case("dachen ㄏㄠˇ tap candidate 3", (viaTap(D, dachenKeys("ㄏㄠˇ"), 3)), data["ㄏㄠˇ"][4])
    box = newSession(D)
    press(box, dachenKeys("ㄊㄧㄝˇ"))
    first, last, more = hintOf(box)
    case("dachen ㄊㄧㄝˇ shows 5 candidates, no …", ("%d %s"):format(last - first - 1, tostring(more)), "5 false")
    case("dachen ㄊㄧㄝˇ tap candidate 5", (viaTap(D, dachenKeys("ㄊㄧㄝˇ"), 5)), data["ㄊㄧㄝˇ"][6])
end

-- Tap on "[" = first candidate. Tap on "]" = last candidate, or "…" when it is shown.
for _, s in ipairs(SYLLABLES) do
    local box = newSession(s[2])
    press(box, s[3])
    local first, last, more = hintOf(box)
    tapAt(box, first)
    case(s[1] .. ' tap "[" = 1st candidate', box:text(), viaKeys(s[2], s[3], 1))
end
do
    local box = newSession(D)
    press(box, dachenKeys("ㄏㄠˇ"))
    local _first, last = hintOf(box)
    tapAt(box, last)
    case('dachen ㄏㄠˇ tap "]" without … = last candidate', box:text(), data["ㄏㄠˇ"][4])
    box = newSession(D)
    press(box, dachenKeys("ㄋㄧˇ"))
    local first, last2, more = hintOf(box)
    tapAt(box, last2)
    local first2, _last3, more2 = hintOf(box)
    case('dachen ㄋㄧˇ tap "]" with … = next candidates (not confirmed)',
        ("%s %s %s"):format(tostring(more), tostring(more2), tostring(box.charlist[first2 + 1])),
        ("true true %s"):format(data["ㄋㄧˇ"][1 + 5 + 1]))
end

-- Tap on "…": the next 5 candidates, not confirmed. Then tap the 2nd of them.
for _, s in ipairs(SYLLABLES) do
    local box = newSession(s[2])
    press(box, s[3])
    local first, last, more = hintOf(box)
    case(s[1] .. " ㄋㄧˇ has the … mark", tostring(more), "true")
    local shown = last - first - 2
    tapAt(box, last - 1)
    local first2, last2 = hintOf(box)
    case(s[1] .. ' tap "…" does not confirm (hint still there, 5 more shown)',
        ("%s %s"):format(tostring(first2 ~= nil), tostring(last2 - first2 - 2)), "true 5")
    local ref5 = newSession(s[2])
    press(ref5, concat(s[3], arrows(shown)))
    case(s[1] .. ' tap "…" gives the same text as 5 x →', box:text(), ref5:text())
    tapAt(box, first2 + 2)
    local ref = viaKeys(s[2], s[3], shown + 2)
    case(s[1] .. ' tap "…", then the 2nd candidate = 7 x → + space', box:text(), ref)
end

-- Tap outside the hint = confirm (like before), and the tap goes to the original onTapTextBox.
for _, s in ipairs(MULTI) do
    local box = newSession(s[2])
    press(box, s[3])
    local g = gestureAt(box, 1) -- the first character, left of the hint
    local result = box:onTapTextBox(nil, g)
    case(s[1] .. " tap on text before the hint confirms",
        box:text(), viaKeys(s[2], s[3], 0))
    case(s[1] .. " tap on text before the hint calls the original", tostring(result) .. box.tap_calls, "original1")
    case(s[1] .. " the original gets the gesture", tostring(box.tap_ges == g), "true")
end
do
    -- Right of the text, and below it.
    local box = newSession(D)
    press(box, dachenKeys("ㄋㄧˇ"))
    box:onTapTextBox(nil, gestureAtXY(CPL * CW - 5, LH / 2))
    case("dachen tap right of the hint confirms", box:text(), data["ㄋㄧˇ"][1] .. "")
    box = newSession(D)
    press(box, dachenKeys("ㄋㄧˇ"))
    box:onTapTextBox(nil, gestureAtXY(10, LH * 5))
    case("dachen tap below the text confirms", box:text(), data["ㄋㄧˇ"][1] .. "")
    case("dachen tap below the text calls the original", tostring(box.tap_calls), "1")
end

-- The hint is on two lines (cursor at 17th char: "[" is the last char of line 1 ... see below).
do
    -- 17 filler chars: 你 = 18, "[" = 19, 1st candidate = 20 (end of line 1),
    -- 2nd to 5th candidate = 21 to 24, "…" = 25, "]" = 26 (all on line 2).
    local filler = ("一"):rep(CPL - 3)
    local function wrapped()
        local box = newSession(D, nil, filler)
        press(box, dachenKeys("ㄋㄧˇ"))
        return box
    end
    local box = wrapped()
    local first, last = hintOf(box)
    local _x, y_first = box.text_widget.text_widget:_getXYForCharPos(first)
    local _x2, y_last = box.text_widget.text_widget:_getXYForCharPos(last)
    case("two-line hint: the hint is on two lines", tostring(y_first ~= y_last), "true")
    tapAt(box, last - 2) -- the 5th candidate, on line 2 (… is last-1)
    case("two-line hint: tap on the 5th candidate on line 2",
        box:text(), filler .. data["ㄋㄧˇ"][1 + 5])
    box = wrapped()
    first, last = hintOf(box)
    tapAt(box, first + 1) -- a candidate on the first line
    case("two-line hint: tap on the 1st candidate on line 1", box:text(), filler .. data["ㄋㄧˇ"][2])
    -- Right of the end of line 1: the char at that place is the first one of line 2 (a candidate).
    -- This must not pick it.
    box = wrapped()
    first, last = hintOf(box)
    local g = gestureAtXY(CPL * CW + 20, LH / 2)
    local raw = box.text_widget.text_widget:getCharPosAtXY(g.pos.x - FRAME_X - OFFSET, g.pos.y - FRAME_Y - OFFSET)
    case("two-line hint: (check) the tap right of line 1 maps to a char in the hint",
        tostring(raw > first and raw <= last), "true")
    box:onTapTextBox(nil, g)
    case("two-line hint: tap right of the end of line 1 confirms, picks nothing",
        box:text(), filler .. data["ㄋㄧˇ"][1])
end

-- No candidates: the original onTapTextBox runs.
for _, s in ipairs(SYLLABLES) do
    local box = newSession(s[2])
    box:onTapTextBox(nil, gestureAtXY(10, 10))
    case(s[1] .. " tap without candidates calls the original", tostring(box.tap_calls), "1")
    press(box, concat(s[3], { " " }))
    box:onTapTextBox(nil, gestureAt(box, 1))
    case(s[1] .. " tap after confirming calls the original, text kept",
        tostring(box.tap_calls) .. box:text(), "2" .. data["ㄋㄧˇ"][1])
end
do
    -- "Show character candidates" is off: there is no hint, so a tap works as before.
    G_reader_settings:readSetting("keyboard_zhuyin_dachen_settings").show_candi = false
    local box = newSession(D)
    press(box, dachenKeys("ㄋㄧˇ"))
    box:onTapTextBox(nil, gestureAt(box, 1))
    case("dachen tap with candidates hidden calls the original", tostring(box.tap_calls) .. box:text(), "1" .. data["ㄋㄧˇ"][1])
    G_reader_settings:readSetting("keyboard_zhuyin_dachen_settings").show_candi = true
end
do
    -- No frame size yet (the input box was not painted since the last change): the original runs.
    local box = newSession(D)
    press(box, dachenKeys("ㄋㄧˇ"))
    local first = hintOf(box)
    local g = gestureAt(box, first + 2)
    box._frame_textwidget.dimen = nil
    box:onTapTextBox(nil, g)
    case("dachen tap before the first paint (no dimen) confirms", tostring(box.tap_calls) .. box:text(), "1" .. data["ㄋㄧˇ"][1])
end

-- Speed: a tap on candidate k edits the real input box once (one addChars), not k times.
-- Expected edits: delete hint + stage chars, add the new text once, then delete the hint (separate).
for _, s in ipairs { { "dachen one syllable", D, dachenKeys("ㄋㄧˇ"), 1 },
                     { "dachen two syllables", D, dachenKeys("ㄋㄧˇㄏㄠˇ"), 2 },
                     { "hsu one syllable", H, chars("nef"), 1 } } do
    local box = newSession(s[2])
    press(box, s[3])
    local first, last = hintOf(box)
    local hint = last - first + 1
    local add0, del0 = box.add_calls, box.del_calls
    tapAt(box, first + 3)
    case(s[1] .. " tap candidate 3: addChars calls on the real box", tostring(box.add_calls - add0), "1")
    case(s[1] .. " tap candidate 3: delChar calls on the real box", tostring(box.del_calls - del0),
        tostring((hint + s[4]) + hint))
end

-- Other keys keep working after a tap: arrows, space, backspace.
do
    local box = newSession(D)
    press(box, dachenKeys("ㄋㄧˇ"))
    local first = hintOf(box)
    tapAt(box, first + 2)
    press(box, dachenKeys("ㄏㄠˇ"))
    press(box, { "<RIGHT>", " " })
    case("dachen tap candidate, next syllable, → and space", box:text(), data["ㄋㄧˇ"][3] .. data["ㄏㄠˇ"][2])
    press(box, { "<BS>" })
    case("dachen backspace after a tap deletes the last char", box:text(), data["ㄋㄧˇ"][3])
end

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
