-- KOReader user patch: Zhuyin (Bopomofo) keyboards, Dachen and Hsu layouts.
-- Copy this file and the "zhuyin" folder to koreader/patches/.
-- Priority 2 = late: runs after KOReader has loaded its own modules.

local DataStorage = require("datastorage")
local dir = DataStorage:getPatchesDir() .. "/zhuyin"

package.preload["zhuyin/common"] = function()
    return dofile(dir .. "/common.lua")
end
package.preload["zhuyin/data"] = function()
    return dofile(dir .. "/data.lua")
end
package.preload["ui/data/keyboardlayouts/zh_TW_dachen_keyboard"] = function()
    return dofile(dir .. "/zh_TW_dachen_keyboard.lua")
end
package.preload["ui/data/keyboardlayouts/zh_TW_hsu_keyboard"] = function()
    return dofile(dir .. "/zh_TW_hsu_keyboard.lua")
end

local VirtualKeyboard = require("ui/widget/virtualkeyboard")
VirtualKeyboard.lang_to_keyboard_layout.zh_TW_dachen = "zh_TW_dachen_keyboard"
VirtualKeyboard.lang_to_keyboard_layout.zh_TW_hsu = "zh_TW_hsu_keyboard"
VirtualKeyboard.lang_has_submenu.zh_TW_dachen = true
VirtualKeyboard.lang_has_submenu.zh_TW_hsu = true

local Language = require("ui/language")
Language.language_names.zh_TW_dachen = "注音（大千）"
Language.language_names.zh_TW_hsu = "注音（許氏）"
