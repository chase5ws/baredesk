# BareDesk

[English](README.md)

每個螢幕都有乾淨的桌面和更好用的 Dock，從 macOS 選單列或 CLI 控制。

![BareDesk](docs/screenshot.png)

## 功能

| 功能 | 說明 |
| --- | --- |
| Clean Desktop（乾淨桌面） | 隱藏所有螢幕的桌面圖示與小工具，關閉時自動還原原本的設定。 |
| Hide Dock（隱藏 Dock） | 透過自動隱藏加上超長延遲讓原生 Dock 不再出現，關閉時自動還原原本的 Dock 設定。 |
| BareDesk Dock | 可選用的替代 Dock，每個螢幕都有。正在用的螢幕顯示完整 Dock，其他螢幕只列出開在那裡的 App。另有滑過放大、啟動器、視窗縮圖、快速設定與工作列模式。 |
| 桌布記憶 | 記住每個螢幕目前的桌布，或將指定圖片套用到所有螢幕，並在開啟乾淨桌面時自動套用。 |
| 選單列與 CLI | 不帶參數啟動選單列 App，帶參數即為 CLI，方便腳本與自動化操作。 |
| 登入時啟動 | 透過 `SMAppService` 提供選用的開機自動啟動功能。 |

## 安裝

需要 macOS 15（Sequoia）或以上版本。下面的 0.1.0 是最後支援 macOS 14 的版本，不含 BareDesk Dock。

### 下載預先編譯的 App

1. 下載 [BareDesk-0.1.0.dmg](https://github.com/chase5ws/baredesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg)。
2. 打開後，把 **BareDesk** 拖到 **Applications**。
3. 從「應用程式」開啟 BareDesk。它只出現在選單列，不會有視窗或 Dock 圖示。由於此 App 採 ad-hoc 簽章且未經 Apple 公證，第一次開啟時 macOS 會攔截，請至「**系統設定 > 隱私權與安全性**」允許開啟。

### 自行編譯

需要 Swift 6（Xcode Command Line Tools）。

```bash
git clone https://github.com/chase5ws/baredesk.git
cd baredesk
bash scripts/build-app.sh
```

執行後會產出 `build/BareDesk.app` 與 `build/BareDesk-0.2.0.zip`。

若要直接從 SwiftPM 編譯並執行 CLI：

```bash
swift build -c release
.build/release/baredesk --help
```

## BareDesk Dock

![BareDesk Dock](docs/dock/dock.png)

在選單列打開 **BareDesk Dock**。之後 BareDesk 開啟時它會一起出現、結束時一起關閉，並還原 macOS 的 Dock。

- **權限只給一次。** Dock 由 BareDesk 啟動，macOS 把兩者當成同一個 App。在「**系統設定 > 隱私權與安全性 > 輔助使用**」允許 **BareDesk**，才能列出並移動視窗；想看視窗縮圖再允許「**螢幕錄製**」。其他功能不需要權限。
- **原本用 ProperBar？** 第一次開啟時會複製一次釘選與設定。
- **嵌入其他 App。** 其他 App 可以把 `BareDesk.app/Contents/MacOS/baredesk-dock --hosted` 當子程式啟動，Dock 會使用該 App 的權限，並跟著它結束。
- 藍牙開關、螢幕亮度、視窗查詢與鎖定螢幕使用 macOS 未公開的 API；未來若被移除，只有該項功能會消失。

BareDesk Dock 以 Manuel Landreau 的 [ProperBar](https://github.com/manuelLandreau/proper-bar) 為基礎。

## CLI 用法

同一個 `baredesk` 執行檔帶上參數即可作為 CLI 使用（亦可直接呼叫 App 內的 `BareDesk.app/Contents/MacOS/baredesk`）：

```bash
baredesk status
baredesk status --json
baredesk clean on
baredesk clean off
baredesk dock hide
baredesk dock show
baredesk wallpaper remember
baredesk wallpaper set /path/to/wallpaper.png
baredesk --help
baredesk --version
```

結束代碼：
- `0`：成功
- `1`：操作失敗（例如找不到桌布檔案、Dock 重啟失敗）
- `2`：用法錯誤（指令或參數錯誤，訊息輸出至 stderr）

## 還原方式

直接從選單列取消勾選，或執行：

```bash
baredesk clean off
baredesk dock show
```

如果在關閉功能前就移除了 BareDesk，可手動還原 macOS 預設值：

```bash
defaults delete com.apple.WindowManager StandardHideDesktopIcons
defaults delete com.apple.WindowManager StandardHideWidgets
defaults delete com.apple.WindowManager StageManagerHideWidgets
defaults delete com.apple.dock autohide
defaults delete com.apple.dock autohide-delay
defaults delete com.apple.dock autohide-time-modifier
killall Dock
```

## 運作原理

BareDesk 會讀寫 macOS 標準的偏好設定網域，並在共用的 UserDefaults suite `io.github.chase5ws.baredesk.state` 中備份原本的設定值，讓選單列 App 與 CLI 共用同一份狀態。重複開啟已啟用的項目不會覆蓋原本的備份。

- **Clean Desktop（`com.apple.WindowManager`）**
  - `StandardHideDesktopIcons` = `true`
  - `StandardHideWidgets` = `true`
  - `StageManagerHideWidgets` = `true`
- **Hide Dock（`com.apple.dock`）**
  - `autohide` = `true`
  - `autohide-delay` = `100000.0`
  - `autohide-time-modifier` = `0.0`
  - 透過 `killall Dock` 重新啟動 Dock 使設定生效。
- **桌布**
  - 以每個螢幕的 UUID（`CGDisplayCreateUUIDFromDisplayID`）對應桌布路徑並存於 `io.github.chase5ws.baredesk.state`，透過 `NSWorkspace.setDesktopImageURL` 套用圖片。

## 常見問題（FAQ）

**開啟 Clean Desktop 會刪除我的桌面檔案嗎？**
不會。它只會調整 macOS 的顯示偏好設定來隱藏桌面圖示與小工具，`~/Desktop` 內的檔案完全不會被移動或刪除。

**為什麼 Hide Dock 是用自動隱藏加超長延遲？**
macOS 沒有提供真正關閉 Dock 的官方選項。將 `autohide` 設為 `true` 並把 `autohide-delay` 設為 `100000` 秒，可以在日常使用時避免 Dock 彈出，同時也能乾淨還原。

**為什麼點擊桌布時圖示偶爾會暫時出現？**
在 macOS Sonoma 以上版本，「點一下桌布來顯示桌面」功能可能會在點擊桌布空白處時暫時顯示桌面項目。

**為什麼第一次打開會出現安全性警告？**
BareDesk 未經 Apple 公證（Notarization）。第一次打開時請至「**系統設定 > 隱私權與安全性**」點選「**強制打開**」。

## 給 AI 代理使用

BareDesk 提供穩定的 CLI 與 JSON 狀態輸出：

```bash
baredesk status --json
```

輸出格式：

```json
{"clean":false,"dockHidden":false,"version":"0.2.0","wallpapers":0}
```

在修改使用者的桌面或 Dock 設定之前，請先執行 `baredesk status --json` 確認目前狀態。建置、測試與隔離環境變數請參考 [AGENTS.md](AGENTS.md) 與 [llms.txt](llms.txt)。

## 授權條款

[MIT](LICENSE)。BareDesk Dock 含有同為 MIT 授權的 ProperBar 程式碼：[LICENSES/ProperBar.txt](LICENSES/ProperBar.txt)。BareDesk 是獨立的開源專案，與 Apple、ProperBar 無關。
