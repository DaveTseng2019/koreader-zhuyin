# koreader-zhuyin：KOReader 注音鍵盤

這個 user patch 為 KOReader 加入兩種注音鍵盤：

- 注音（大千）：標準注音鍵盤。
- 注音（許氏）：用英文字母鍵輸入注音。

兩種鍵盤都是在螢幕上點按，不需要實體鍵盤。
適用於沒有實體鍵盤的電子書閱讀器，例如 Kindle Oasis 2。

Android 版：[zhuyin-android](https://github.com/DaveTseng2019/zhuyin-android)。
它使用同一份字典與同樣的大千、許氏按鍵對照。

## 測試狀態

- 已在 Linux 版 KOReader v2026.07.1 測試：鍵盤畫得出來，兩種鍵盤都能輸入「你」。
- 單元測試（`tests/run.lua`）83 項通過（官方 v2026.07.1 與 koreader-tategumi 每夜版的 `frontend` 各跑一次）。
- 已在支援直排的分支 [koreader-tategumi](https://github.com/m-tky/koreader-tategumi) v2026.10.1 測試（Linux 模擬器）：兩種鍵盤都正常，不用修改 patch。
- 已在 Kindle Oasis 2 實機測試（koreader-tategumi v2026.10.1）：注音輸入正常。
- 已在 Kindle Oasis 2 實機測試（koreader-tategumi 每夜版 v2026.12.13-200，2026-12-17）：注音輸入正常。
- 點選候選字（2026-12-17）：已在 koreader-tategumi 每夜版的 Linux 模擬器測試（真的滑鼠點按，螢幕 1264×1680、300 dpi，與 Kindle Oasis 2 相同）。
  大千與許氏各 13 項都通過，包含候選字跨兩行。**還沒有在 Kindle 實機測試點選。**

## 安裝

1. 把 `patches/` 資料夾裡的內容複製到裝置上 KOReader 的 `koreader/patches/` 資料夾。
2. 複製之後，`koreader/patches/` 裡要有：
   - `2-zhuyin-keyboard.lua`
   - `zhuyin/`（資料夾，內含 `common.lua`、`data.lua`、`zh_TW_dachen_keyboard.lua`、`zh_TW_hsu_keyboard.lua`）
3. 重新啟動 KOReader。
   user patch 只在 KOReader 啟動時載入。

如果 `koreader/patches/` 資料夾不存在，請自己建立。

## 啟用

1. 開啟選單：設定（齒輪）→ Device → Keyboard → Keyboard layouts。
2. 翻到清單的最後一頁，勾選「注音（大千）」與「注音（許氏）」。
3. 開啟任何文字輸入框，例如檔案瀏覽器的搜尋。
4. 短按鍵盤上的 🌐 鍵，依序切換已勾選的鍵盤。
5. 也可以長按 🌐，再按「⋮」，開啟「Keyboard layout」對話框。
   選「注音（大千）」或「注音（許氏）」，再按「Switch to layout」。
   長按後的小選單會把兩種注音都顯示成「zh」。

啟用「Remember last layout」後，KOReader 會記住上次用的鍵盤。

## 大千鍵盤的用法

鍵盤的第一列有 11 個鍵：ㄅ ㄉ ˇ ˋ ㄓ ˊ ˙ ㄚ ㄞ ㄢ ㄦ。
第二至四列是其他注音符號。聲調鍵在第一列。

1. 照順序按：聲母 → 介音 → 韻母 → 聲調。
   例：按 ㄋ ㄧ ˇ，輸入框會出現「你」。
2. 第一聲沒有符號。
   按空白，或直接按下一個字的第一個符號。
3. 繼續按下一個音，就會接在前一個字後面。
   例：按 ㄋ ㄧ ˇ ㄏ ㄠ ˇ，輸入框會出現「你好」。
4. 輸入框會先顯示最常用的字，後面有 `[…]` 顯示其他候選字。
5. 按 → 換成下一個候選字。按 ← 換回上一個。
   → 與 ← 只換最後一個音節的字。
6. 也可以直接點 `[…]` 裡的候選字：點到的字會變成最後一個音節的字，並且確認。
   結果和按 → 幾次再按空白一樣。
   - 點 `[`：選第一個候選字。
   - 點 `]`：有 `…` 時等於點 `…`；沒有 `…` 時選最後一個候選字。
   - 點 `…`：換成下一批候選字（不確認）。再點新的候選字就能選。
7. 按空白確認。
   點 `[…]` 以外的地方也會確認，並且和以前一樣處理那一下點按。
8. 按退格鍵會先刪掉最後一個注音符號。

按 ⌥ 鍵（SYM）切到符號層。
符號層有數字、全形標點與常用符號。

## 許氏鍵盤的用法

許氏鍵盤用 26 個英文字母（不用 q）。
每個字母鍵的右上角會顯示它對應的注音。
有些字母對應兩個以上的注音。
這時候選字會一起列出，最常用的字排在前面。

| 字母 | 注音 | 字母 | 注音 | 字母 | 注音 |
| --- | --- | --- | --- | --- | --- |
| a | ㄘ ㄟ | j | ㄐ ㄓ ˋ | s | ㄙ ˙ |
| b | ㄅ | k | ㄎ ㄤ | t | ㄊ |
| c | ㄒ ㄕ | l | ㄌ ㄥ ㄦ | u | ㄩ |
| d | ㄉ ˊ | m | ㄇ ㄢ | v | ㄑ ㄔ |
| e | ㄧ ㄝ | n | ㄋ ㄣ | w | ㄠ |
| f | ㄈ ˇ | o | ㄡ | x | ㄨ |
| g | ㄍ ㄜ | p | ㄆ | y | ㄚ |
| h | ㄏ ㄛ | r | ㄖ | z | ㄗ |
| i | ㄞ | | | | |

1. 照順序按：聲母 → 介音 → 韻母。
   例：按 n e f，輸入框會出現「你」（ㄋ ㄧ ˇ）。
2. d、f、j、s 在音節後面是聲調：d = ˊ，f = ˇ，j = ˋ，s = ˙。
3. 第一聲沒有符號。
   要輸入第一聲，按空白。
   如果第一聲後面要接下一個字，請先按空白，再按下一個字。
4. 候選字、點選候選字、→、←、空白與退格鍵的用法與大千鍵盤相同。
5. 按 q 會直接輸入英文字母 q。

## 設定

選單：設定（齒輪）→ Device → Keyboard → Layout-specific keyboard settings。
每個鍵盤有一個選項「Show character candidates」。
關閉它，輸入框就不會顯示 `[…]` 候選字。

## 限制

- 只有單字。沒有詞庫，沒有詞組聯想。
- 沒有學習功能。候選字的順序固定。
- 候選字的順序來自字頻，不看前後文。
  同音字多時，用 → 或直接點候選字找字。
- 候選字很小。在 300 dpi 的螢幕（例如 Kindle Oasis 2）上，一個候選字約 3.6 mm 寬、4.7 mm 高；
  `[` 與 `]` 只有約 1.2 mm 寬。點不準時，改按 →。
- 點選候選字只在候選字顯示的時候有效。關掉「Show character candidates」就沒有這個功能。
- 大千鍵盤的第二、三列只有 10 個鍵，所以比第一列窄，並置中。
- 沒有注音的標點與符號，請用 ⌥ 切到符號層。
- 兩個鍵盤共用一份字典，所以第一次開啟鍵盤時要載入約 200 KB 的資料。

## 開發

重新產生字典：

    node tools/gen-data.mjs <來源資料夾> [輸出檔]

來源資料夾要有 McBopomofo 的 `BPMFBase.txt` 與 `phrase.occ`（commit 見 `NOTICE`）。

執行單元測試（需要 LuaJIT 與 KOReader v2026.07.1 的 `frontend` 資料夾）：

    KOREADER_FRONTEND=<koreader>/frontend luajit tests/run.lua

單元測試用假的輸入框與假的排版，不會量真正的畫面座標。
點選候選字的座標換算要在模擬器或實機用手點一次才算驗證過。

在 Linux 版 KOReader 上測試時，要在 `settings.reader.lua` 加上
`["virtual_keyboard_enabled"] = true`，螢幕鍵盤才會出現。
Kindle 不需要這個設定。

## 來源與授權

- 程式：AGPL-3.0（與 KOReader 相同）。見 `LICENSE`。
  鍵盤的程式結構參考 KOReader 的 `zh_CN_keyboard.lua`。
- 字典資料：[小麥注音 McBopomofo](https://github.com/openvanilla/McBopomofo)（MIT 授權）。
  固定的 commit 是 `77dd797f7b33fcc4ec5e2c0b007f1d200f5d51ba`。
  資料檔是 `Source/Data/BPMFBase.txt` 與 `Source/Data/phrase.occ`。
- 許氏鍵位：對照新酷音 [libchewing](https://github.com/chewing/libchewing) 的 `hsu.rs` 對照表。
  沒有複製 libchewing 的程式碼。
- 授權文字與出處見 `NOTICE`。
