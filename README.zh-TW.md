# BareDesk

[English](README.md)

透過 macOS 選單列或 CLI，一鍵讓所有螢幕的桌面保持乾淨。

![BareDesk](docs/screenshot.png)

## 功能

| 功能 | 說明 |
| --- | --- |
| Clean Desktop（乾淨桌面） | 隱藏所有螢幕的桌面圖示與小工具，關閉時自動還原原本的設定。 |
| Hide Dock（隱藏 Dock） | 透過自動隱藏加上超長延遲讓原生 Dock 不再出現，關閉時自動還原原本的 Dock 設定。 |
| 桌布記憶 | 記住每個螢幕目前的桌布，或將指定圖片套用到所有螢幕，並在開啟乾淨桌面時自動套用。 |
| 選單列與 CLI | 單一執行檔：不帶參數啟動選單列 App，帶參數即為 CLI，方便腳本與自動化操作。 |
| 登入時啟動 | 透過 `SMAppService` 提供選用的開機自動啟動功能。 |

## 安裝

需要 macOS 14（Sonoma）或以上版本。

### 下載預先編譯的 App

1. 下載 [BareDesk-0.1.0.dmg](https://github.com/chase5ws/baredesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg)。
2. 打開後，把 **BareDesk** 拖到 **Applications**。
3. 從「應用程式」開啟 BareDesk。它只出現在選單列，不會有視窗或 Dock 圖示。由於此 App 採 ad-hoc 簽章且未經 Apple 公證，第一次開啟時 macOS 會攔截，請至「**系統設定 > 隱私權與安全性**」允許開啟。

### 自行編譯

需要 Swift 5.9+（Xcode Command Line Tools）。

```bash
git clone https://github.com/chase5ws/baredesk.git
cd baredesk
bash scripts/build-app.sh
```

執行後會產出 `build/BareDesk.app` 與 `build/BareDesk-0.1.0.zip`。

若要直接從 SwiftPM 編譯並執行 CLI：

```bash
swift build -c release
.build/release/baredesk --help
```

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
{"clean":false,"dockHidden":false,"version":"0.1.0","wallpapers":0}
```

在修改使用者的桌面或 Dock 設定之前，請先執行 `baredesk status --json` 確認目前狀態。建置、測試與隔離環境變數請參考 [AGENTS.md](AGENTS.md) 與 [llms.txt](llms.txt)。

## 授權條款

[MIT](LICENSE)
