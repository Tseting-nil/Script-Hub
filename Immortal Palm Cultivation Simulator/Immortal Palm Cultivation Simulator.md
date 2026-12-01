# 一掌轟仙界 (Immortal Palm: Cultivation Simulator) - 自動化與輔助控制台功能列表

本文件整理並記錄了 `介面.lua` 腳本（`v1.2.0`）中所包含的所有核心功能、自動化模組與系統設定。

---

## 1. 主要功能 (Main - 核心自動化)

### 自動刷寶 (Auto Farm)
* **啟用自動連發 (Auto Loop Launch)**：自動踩上發功台（`LaunchStrip`）並循環發射。
* **力量鎖定（攔截改寫）(Power Lock)**：透過 Hook `ThrowRelease` 精準鎖定目標力量。
* **自動發射（蓄力到達即放）(Auto Release)**：蓄力到達目標時間後自動觸發發射。
* **力量選擇 (Target Power)**：可選 `0`、`5`、`10`、`15`、`17`、`20` 或 `Random`（隨機）。
* **跳過光波飛行／特寫 (Skip Wave Flight)**：停用 `Combat` 飛行動畫連線並即時恢復鏡頭。
* **跳過開寶動畫 (Skip Treasure Reveal)**：自動啟用 `PassSkipReveal` 跳過開寶演出。
* **自動合成 (Auto Merge)**：自動執行 `MergeAll` 合成法寶。

### 本命法寶 (Natal Weapon)
* **自動精煉 (Auto Refine)**：自動精煉本命武器。
* **自動升級傷害 (Auto Upgrade Damage)**：自動升級本命武器傷害。
* **自動升級速度 (Auto Upgrade Speed)**：自動升級本命武器速度。

### 修煉 (Cultivation)
* **自動灌頂 (Auto Qi Boost)**：自動點擊 x2 靈氣氣泡。
* **自動裝配最好法寶 (Auto Equip Best Treasures)**：一鍵觸發 `AutoArrange` 自動裝配最佳法寶。
* **自動抽籤 (Auto Daily Fortune)**：自動領取每日免費運勢籤。
* **自動渡劫 (Auto Tribulation)**：成功率達 100% 或可化神突破時自動渡劫。
* **自動去修煉 (Auto Go To Train)**：走遊戲內「回洞府」傳送與尋路自動回蓮花壇修煉。
* **一鍵去修煉 (Go To Train Now)**：立即手動執行回洞府並前往蓮花壇修煉。

---

## 2. 戰鬥系統 (Battle - 試煉與 Boss)

### 墜魔谷 (Fallen Demon Valley)
* **自動戰鬥 (Auto Trial)**：自動進入墜魔谷並於通關後繼續挑戰（關閉或挑戰失敗自動離開，**不儲存於本地配置**以避免重啟腳本時自動進入打不過的關卡）。
* **自動攻擊 (Auto Attack)**：依攻速自動群體攻擊墜魔谷怪物。
* **墜魔谷等級 (Trial Floor)**：輸入目標層數（留空則自動挑戰最高層）。
* **自動下一關 (Auto Next Floor)**：開啟時通關自動進入下一關；關閉時重複刷當前層。
* **離開墜魔谷 (Leave Trial)**：一鍵發送 `TrialLeave` 離開試煉。

### 心魔劫 (Heart Demon)
* **進入心魔劫 (Enter Heart Demon)**：一鍵進入心魔劫（`DemonEnter`）。
* **自動攻擊心魔 (Auto Hit Heart Demon)**：自動發送 `DemonHit` 攻擊心魔。
* **離開心魔劫 (Leave Heart Demon)**：一鍵離開心魔劫（`DemonLeave`）。

### 妖王降臨（Boss）(World Boss)
* **自動打妖王 (Auto World Boss)**：妖王出現時自動離開修煉並連發攻擊，Boss 開盾時自動切換為完美一擊（最大力量）破盾。
* **自動抽妖王遺寶 (Auto Claim Boss Relic)**：妖王結算彈出遺寶視窗時自動開始抽獎領取。
* **立即抽妖王遺寶 (Claim Boss Relic Now)**：手動觸發領取妖王遺寶獎勵。

---

## 3. 靈寵系統 (Pets - 孵化、合成與抽蛋)

### 蛋與靈寵 (Eggs & Pets)
* **自動放蛋孵化 (Auto Hatch Eggs)**：靈獸巢有空位且背包有蛋時自動放入孵化。
* **自動領取孵化 (Auto Claim Hatched)**：孵化完成後自動領取靈寵。
* **自動裝配最強靈寵 (Auto Equip Best Pet)**：自動裝配目前擁有的最高階靈寵。
* **一鍵操作按鈕**：提供 **一鍵放蛋 (Hatch All Now)**、**一鍵領取孵化 (Claim All Now)** 與 **裝配最強靈寵 (Equip Best Pet)** 手動按鈕。
* **靈寵合成投入數量 (Pet Fuse Count)**：可選擇投入 `2`、`3`、`4` 或 `5` 隻（5 隻為 100% 成功率）。
* **自動合成靈寵 (Auto Fuse Pets)**：自動以設定數量執行 `PetFuse` 合成同種同階靈寵。
* **單次合成靈寵 (Fuse Pets Once)**：手動執行一次靈寵合成。

### 商店與抽蛋 (Egg Shop)
* **購買數量 (Buy Count)**：可選擇 `1` 抽或 `10` 連抽。
* **自動購買寵物蛋 (Auto Buy Pet Eggs)**：自動執行 `PetCoinGacha` 購買寵物蛋（支援 1 / 10 抽）。
* **單次購買寵物蛋 (Buy Pet Egg Once)**：手動購買一次寵物蛋。
* **跳過動畫 (Skip Gacha Animation)**：停用 `PetGacha` 抽蛋動畫監聽連線，直接跳過開蛋演出。

### 開蛋控制台 (Gacha Console)
* **抽取日誌 (Gacha Log)**：即時顯示寵物蛋購買、孵化與合成紀錄（最多保留 300 行）。
* **清除日誌 (Clear Log)**：清空控制台顯示紀錄。

---

## 4. 商店升級 (Shop - 功法與設施)

### 功法 (Techniques)
* **自動購買功法 (Auto Buy Techniques)**：自動購買下一階可用功法。
* **自動裝配功法 (Auto Equip Best Technique)**：自動裝配已擁有的最高階功法。

### 蓮花壇 (Lotus Altar)
* **自動購買蓮花壇 (Auto Buy Lotus Altar)**：自動升級購買下一階蓮花壇修煉設施。

---

## 5. 系統設定 (Settings)
* **介面與主題 (UI & Theme)**：採用 `SenkoUI`（預設 `Ganyu` 主題），支援以 `LeftAlt` 鍵收合／展開介面，並內建主題分頁。
* **語言選擇 (Interface Language / i18n)**：支援在 **繁體中文 (ZH-TW)** 與 **English (EN)** 之間切換，並提供 **重新載入腳本 (Reload Script)** 一鍵熱重載套用。
* **自適應語系偵測**：啟動時自動讀取 `Tsetingnil_script/keysystem.json` 的配置以載入對應語言。
* **配置存取與管理 (Configuration Management)**：
  * **自動儲存配置 (Auto Save Config)**：修改任何選項後自動儲存至本地檔案 `Tsetingnil_script/Immortal_Palm_Cultivation_Simulator/config.json`。
  * **儲存配置 (Save Config)**：手動寫入目前設定至本地檔案。
  * **載入配置 (Load Config)**：手動重新讀取本地配置檔案。
  * **重置為預設配置 (Reset Default Config)**：還原所有設定為預設值。
* **防斷線與網路檢測 (Anti-Disconnect & Auto Rejoin)**：
  * **斷線自動重連 (Auto Rejoin)**：監控 `ErrorPrompt` 斷線視窗，確認外部網路連通後自動漸進重試重連。
  * **檢測外部網路 (Test External Network)**：手動測試外部網路連線狀態。
  * **立即重連伺服器 (Rejoin Server Now)**：手動立即觸發重新連線。
* **卸載腳本 (Unload Script)**：安全停止所有迴圈、還原 Hook 與連線，並銷毀 GUI 視窗以清理記憶體殘留。
