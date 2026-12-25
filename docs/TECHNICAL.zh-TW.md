# Stilldesk 技術文件

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="../assets/brand/logo-dark.png"><img src="../assets/brand/logo.png" width="128" alt="Stilldesk logo"></picture></p>

每個 Mac 螢幕都有乾淨的桌面、更好用的 Dock，通知也出現在你要的螢幕。選單列 App 加 CLI，免費開源。

![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white) ![macOS](https://img.shields.io/badge/macOS-15%2B-000000?logo=apple&logoColor=white) [![CI](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml/badge.svg)](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/chase5ws/stilldesk)](https://github.com/chase5ws/stilldesk/releases) ![Dependencies](https://img.shields.io/badge/dependencies-0-brightgreen) ![License](https://img.shields.io/badge/license-MIT-blue)

[English](TECHNICAL.md) · **繁體中文** · [網站](https://chase5ws.com/os/stilldesk/) · [下載 0.1.0（.dmg）](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg) · [更新紀錄](../CHANGELOG.md) · [給 AI 代理](../AGENTS.md)

![Stilldesk](screenshot.png)

> Stilldesk 在 2026-12-25 以前叫 BareDesk。原本的設定會沿用；0.1.0 的下載檔還是舊名字。

> 這是完整技術文件；使用說明看 [README](../README.zh-TW.md)。

## 1. 概覽

**問題**：Mac 接了好幾個螢幕時，每個螢幕都被桌面圖示和小工具塞滿，而 macOS 的 Dock 一次只出現在一個螢幕。想關掉圖示和小工具得自己翻 `defaults` 設定鍵，之後要還原成原本的值也很容易弄錯。

**解法**：Stilldesk 是一個 Swift 執行檔，同時是選單列 App 和 CLI。它切換 macOS 用來隱藏桌面圖示、小工具與 Dock 的偏好設定鍵，改之前先備份原本的值，關閉功能時再還原。App 裡另外附 **Stilldesk Dock**：可選用、每個螢幕都有的替代 Dock，以 [ProperBar](https://github.com/manuelLandreau/proper-bar)（MIT）為基礎。

**成果**：按一下（或 `stilldesk clean on`）所有螢幕的桌面就變乾淨，再按一下就恢復。CLI 會輸出固定格式的 JSON，腳本和 AI 代理可以先查狀態再動手。0.1.0 於 2026-12-23 發布；0.2.0（含 Stilldesk Dock）已在 `main`，尚未發布。

## 2. 功能

| 功能 | 說明 |
|---|---|
| **Clean Desktop（乾淨桌面）** | 隱藏所有螢幕的桌面圖示與小工具（`com.apple.WindowManager`），關閉時還原原本的值。 |
| **Hide Dock（隱藏 Dock）** | 用 `autohide` 加 100000 秒延遲讓 macOS Dock 不再出現，並重新啟動 Dock；關閉時還原原本的值。 |
| **Stilldesk Dock** | 可選用的替代 Dock，每個螢幕都有。正在用的螢幕顯示完整 Dock（釘選的 App、Finder、垃圾桶），其他螢幕只列出視窗在那裡的 App。含滑過放大、點按彈跳、啟動跳動、可搜尋並有電源選項的啟動器、視窗縮圖、快速設定、月曆、工作列模式、背景圖片與色調。 |
| **視窗跟著點擊過來** | 在一個螢幕點 Dock 圖示，會把該 App 在另一個螢幕的視窗滑過來（需要輔助使用權限，可在設定關閉）。 |
| **通知移到指定螢幕** | macOS 通知改出現在正在用的螢幕，或你選的螢幕，不再固定在主螢幕。預設關閉，在 Dock 的設定裡打開（需要輔助使用權限）。 |
| **桌布記憶** | 記住每個螢幕的桌布，或把一張圖套用到所有螢幕，並在開啟乾淨桌面時重新套用。 |
| **選單列 App 與 CLI** | 不帶參數啟動選單列 App，帶子指令就是 CLI；`status --json` 輸出固定格式。 |
| **登入時啟動** | 透過 `SMAppService` 提供選用的登入項目。 |
| **英文與繁體中文** | Dock 介面跟著系統語言（`Localization.swift`）。 |

### Stilldesk Dock

![Stilldesk Dock](dock/dock.png)

![Stilldesk Dock 啟動器](dock/launcher.png)

在選單列打開 **Stilldesk Dock**。之後 Stilldesk 開啟時它會一起出現、結束時一起關閉，並還原 macOS 的 Dock。

- **權限只給一次。** Dock 由 Stilldesk 啟動，macOS 把兩者當成同一個 App。在「**系統設定 > 隱私權與安全性 > 輔助使用**」允許 **Stilldesk**，才能列出並移動視窗；想看視窗縮圖再允許「**螢幕錄製**」。其他功能不需要權限。
- **原本用 ProperBar？** 第一次開啟時會複製一次釘選與設定。
- **嵌入其他 App。** 其他 App 可以把 `Stilldesk.app/Contents/MacOS/stilldesk-dock --hosted` 當子程式啟動，Dock 會使用該 App 的權限，並跟著它結束。
- 藍牙開關、螢幕亮度、視窗查詢與鎖定螢幕使用 macOS 未公開的 API；未來若被移除，只有該項功能會消失。

Stilldesk Dock 以 Manuel Landreau 的 [ProperBar](https://github.com/manuelLandreau/proper-bar) 為基礎。

## 3. 系統架構

```mermaid
flowchart LR
    U["使用者"] --> MB["選單列 App<br/>MenuBarApp.swift"]
    U --> CLI["CLI<br/>CLI.swift"]
    S["腳本或 AI 代理"] --> CLI
    subgraph APP["Stilldesk.app/Contents/MacOS"]
        MAIN["stilldesk<br/>main.swift"]
        MB
        CLI
        DOCK["stilldesk-dock<br/>Sources/ProperBar"]
    end
    MAIN -->|"沒有參數"| MB
    MAIN -->|"子指令"| CLI
    subgraph CORE["StilldeskCore 函式庫"]
        CD["CleanDesktop"]
        ND["NativeDock"]
        WP["Wallpapers"]
        DP["DockProcess"]
        PS["PreferencesStore<br/>CFPreferences"]
    end
    MB --> CD
    MB --> ND
    MB --> DP
    CLI --> CD
    CLI --> ND
    CD --> PS
    ND --> PS
    CD --> WP
    DP -->|"以 --hosted 啟動"| DOCK
    PS --> WM[("com.apple.WindowManager")]
    PS --> DK[("com.apple.dock")]
    CD --> ST[("io.github.chase5ws.baredesk.state")]
    ND --> ST
    DP --> ST
    ND -->|"killall Dock"| SYSDOCK["macOS Dock"]
    WP -->|"NSWorkspace setDesktopImageURL"| SCR["各個螢幕"]
    DOCK --> PBC["ProperBarCore<br/>圖示、動畫、螢幕、外觀"]
    DOCK --> TH[("~/Library/Application Support/<br/>BareDesk/dock-theme.json")]
```

| 元件 | 職責 | 技術 |
|---|---|---|
| `Sources/stilldesk/main.swift` | 沒有參數開選單列 App，有參數走 CLI（忽略 `-psn_*`） | Swift |
| `Sources/stilldesk/MenuBarApp.swift` | 選單列圖示與選單：乾淨桌面、隱藏 Dock、Stilldesk Dock、桌布、登入時啟動、關於、結束 | AppKit `NSStatusItem`、`NSMenu`、`SMAppService` |
| `Sources/stilldesk/CLI.swift` | 子指令、JSON 狀態、結束代碼 | Foundation `JSONEncoder` |
| `Sources/StilldeskCore/CleanDesktop.swift` | 備份並設定三個 `WindowManager` 鍵；記住與套用桌布 | `PreferencesStore`、`UserDefaults` |
| `Sources/StilldeskCore/NativeDock.swift` | 備份並設定三個 `com.apple.dock` 鍵；重新啟動 Dock | `CFPreferences`、`/usr/bin/killall` |
| `Sources/StilldeskCore/Wallpapers.swift` | 以螢幕 UUID 對應桌布路徑 | `CGDisplayCreateUUIDFromDisplayID`、`NSWorkspace` |
| `Sources/StilldeskCore/DockProcess.swift` | 啟動、停止 Dock 子程式並記住開關 | `Process`、`UserDefaults` |
| `Sources/StilldeskCore/Preferences.swift` | 版本、網域、環境變數覆寫、`PreferencesStore` 協定 | `CFPreferences` |
| `Sources/ProperBar/` | `stilldesk-dock` 執行檔：工作列、Dock 畫面、啟動器、快速設定、縮圖、設定視窗 | AppKit、SwiftUI、輔助使用 API、ScreenCaptureKit、CoreWLAN |
| `Sources/ProperBar/HostLink.swift` | 父程式結束或收到 `SIGTERM` 時讓 Dock 結束；從 ProperBar 匯入一次設定 | `DispatchSource` |
| `Sources/ProperBarCore/` | 有測試的純邏輯：圖示分組與排序、Dock 動畫、彈跳、正在用的螢幕、視窗跟隨、視窗避讓、外觀檔 | Swift，不含 AppKit 畫面 |

## 4. 主要流程

從 CLI 開關乾淨桌面，以及從選單啟動 Stilldesk Dock。

```mermaid
sequenceDiagram
    autonumber
    actor U as 使用者
    participant C as stilldesk CLI
    participant CD as CleanDesktop
    participant WM as com.apple.WindowManager
    participant ST as state suite
    participant M as 選單列 App
    participant DP as DockProcess
    participant D as stilldesk-dock
    U->>C: stilldesk clean on
    C->>CD: setEnabled(true)
    CD->>WM: 讀取 3 個鍵
    CD->>ST: 存入 cleanDesktop.previous
    CD->>WM: 3 個鍵設為 true
    CD->>CD: 套用記住的桌布
    C-->>U: 結束代碼 0
    U->>C: stilldesk clean off
    CD->>ST: 讀取 cleanDesktop.previous
    CD->>WM: 還原為 true、false 或未設定
    CD->>ST: 刪除備份
    U->>M: 點 Stilldesk Dock
    M->>DP: setEnabled(true)
    DP->>D: 以 --hosted 啟動
    DP->>ST: dockEnabled = true
    U->>M: 結束
    M->>DP: stop，最多等 5 秒
    D->>D: 還原 macOS Dock 後結束
```

1. 功能已經開啟時再開一次，不會覆蓋已存的備份，所以重複 `clean on` 不會弄丟原本的值。
2. 還原時，原本沒設定的鍵會被刪除，而不是設成 `false`。
3. Dock 子程式自己以狀態 0 結束（從它的選單按結束）時，`dockEnabled` 會設為 `false`；當掉則保持開啟，下次啟動會再出現。
4. `stilldesk-dock --hosted` 會監看父程式，父程式結束就跟著結束，macOS Dock 不會一直被藏著。

## 5. 資料模型與介面

### CLI

```bash
stilldesk status
stilldesk status --json
stilldesk clean on
stilldesk clean off
stilldesk dock hide
stilldesk dock show
stilldesk wallpaper remember
stilldesk wallpaper set /path/to/wallpaper.png
stilldesk --help
stilldesk --version
```

同一個執行檔也在 `Stilldesk.app/Contents/MacOS/stilldesk`。`help`、`-h` 同樣印出用法，`-v` 印出版本。

| 結束代碼 | 意義 |
|---|---|
| `0` | 成功 |
| `1` | 操作失敗（例如找不到桌布檔案、Dock 重啟失敗），訊息輸出到 stderr |
| `2` | 用法錯誤（指令或參數錯誤），訊息輸出到 stderr |

`stilldesk status --json` 只輸出這幾個鍵，依字母排序：

```json
{"clean":false,"dockHidden":false,"version":"0.2.0","wallpapers":0}
```

**給 AI 代理**：修改使用者的桌面或 Dock 設定前，先執行 `stilldesk status --json` 確認目前狀態。建置、測試與隔離方式見 [AGENTS.md](../AGENTS.md) 與 [llms.txt](../llms.txt)。

### 會寫入的 macOS 偏好設定

| 功能 | 網域 | 鍵 | 開啟時的值 |
|---|---|---|---|
| 乾淨桌面 | `com.apple.WindowManager` | `StandardHideDesktopIcons` | `true` |
| | | `StandardHideWidgets` | `true` |
| | | `StageManagerHideWidgets` | `true` |
| 隱藏 Dock | `com.apple.dock` | `autohide` | `true` |
| | | `autohide-delay` | `100000.0` |
| | | `autohide-time-modifier` | `0.0` |

`autohide` 為 true 且 `autohide-delay` 至少 1000 時，`status` 會回報 Dock 已隱藏。桌布以螢幕 UUID 為鍵，透過 `NSWorkspace.setDesktopImageURL` 套用。

### Stilldesk 狀態 suite

選單列 App 與 CLI 共用：UserDefaults suite `io.github.chase5ws.baredesk.state`。

| 鍵 | 內容 |
|---|---|
| `cleanDesktop.previous` | 每個 WindowManager 鍵原本的值：`"true"`、`"false"` 或 `"unset"` |
| `cleanDesktop.wallpapers` | 螢幕 UUID → 桌布檔案路徑 |
| `nativeDock.previous` | 三個 Dock 鍵原本的值 |
| `dockEnabled` | Stilldesk Dock 是否跟著 App 一起啟動 |

### 環境變數

| 變數 | 必填 | 用途 |
|---|---|---|
| `STILLDESK_WM_DOMAIN` | 否 | 用其他網域取代 `com.apple.WindowManager`（測試用） |
| `STILLDESK_DOCK_DOMAIN` | 否 | 用其他網域取代 `com.apple.dock`；有設定時絕不執行 `killall Dock` |
| `STILLDESK_STATE_SUITE` | 否 | 用其他 suite 取代 `io.github.chase5ws.baredesk.state` |
| `STILLDESK_SIGN_IDENTITY` | 否 | `scripts/build-app.sh` 使用的簽章身分（預設 ad-hoc `-`） |
| `STILLDESK_KEYCHAIN` | 否 | 存放該簽章身分的鑰匙圈 |

### Stilldesk Dock 外觀檔

`~/Library/Application Support/BareDesk/dock-theme.json` 存放 Dock 的外觀，由設定視窗寫入，其他 App 也可以寫。檔案變動或收到分散式通知 `com.chase5ws.baredesk.theme` 時重新讀取；檔案不存在或格式錯誤就用預設外觀。

```json
{"version":1,"background":{"path":null,"fit":"fill","opacity":1,"blur":0},"tint":null,"tintOpacity":0.3,"clickBounce":true,"magnify":0.5}
```

`version` 必須是 `1`。`path` 是一般圖片檔的絕對路徑（最大 64 MB，不接受符號連結）或 `null`；`fit` 是 `fill` 或 `tile`；`blur` 為 0 到 40；`tint` 是 `#RRGGBB` 或 `null`；其他數字為 0 到 1，超出範圍會被夾住。JSON 檔本身最大 64 KB。

### Stilldesk Dock 設定

設定（在 Dock 自己的選單裡）分成：權限、工作列（模式：工作列、長條 Dock、系統 Dock 外觀；位置；高度 28–80；自動隱藏）、圖示（樣式、大小、內距、間距、指示器、圓角、滑過效果）、啟動器、視窗（分組、點多視窗 App 的行為、App 順序、讓放大的視窗避開工作列、點圖示時把視窗移到這個螢幕、縮圖、通知標記）、螢幕（每個螢幕各列自己的 App、所有螢幕相同、只用一個螢幕；正在用的螢幕顯示完整 Dock；通知顯示在哪個螢幕）、項目（常用項目、系統圖示、日期時間、最右邊的顯示桌面角落）、外觀、系統（隱藏 macOS Dock、登入時打開 Stilldesk）與 Dock 背景與動畫（圖片、不透明度、模糊、色調、點按彈跳、放大）。

## 6. 技術棧

| 層 | 技術 | 原因 |
|---|---|---|
| 語言 | Swift 6 工具鏈，Swift 5 語言模式 | 原生 macOS App，不需執行環境 |
| 建置 | Swift Package Manager（`Package.swift`） | 只裝 Xcode Command Line Tools 就能編譯 |
| 介面 | AppKit（`NSStatusItem`、`NSMenu`）；Dock 用 SwiftUI | 只在選單列、沒有視窗或 Dock 圖示（`LSUIElement`） |
| 系統設定 | `CFPreferences`、`NSWorkspace`、`SMAppService` | 跟 `defaults` 用同樣的鍵，可還原 |
| Dock | 輔助使用 API、ScreenCaptureKit、CoreWLAN、CoreImage | 列出並移動視窗、縮圖、Wi-Fi、圖片模糊 |
| 測試 | swift-testing（`import Testing`），CLI 用 Bash + Python 3 | 單元測試使用隔離的偏好設定網域 |
| CI | GitHub Actions `macos-latest` | 每次推送 `main` 與每個 PR 都建置、測試、打包 |
| 打包 | `codesign`、`ditto`、`hdiutil` | Universal `.app`、`.zip` 與 `.dmg` |
| 相依套件 | 無 | `AGENTS.md` 禁止加入外部 SwiftPM 套件 |

## 7. 目錄結構

```text
.
├── Package.swift                 # StilldeskCore、stilldesk、stilldesk-dock、ProperBarCore、3 個測試目標
├── Sources/
│   ├── StilldeskCore/             # CleanDesktop、NativeDock、Wallpapers、DockProcess、Preferences
│   ├── stilldesk/                 # main.swift、MenuBarApp.swift、CLI.swift
│   ├── ProperBar/                # Stilldesk Dock（編成 stilldesk-dock）、Localization.swift、HostLink.swift
│   └── ProperBarCore/            # Tiles、DockMotion、Bounces、Screens、Following、Fitting、DockTheme、NotificationMover
├── Tests/
│   ├── StilldeskCoreTests/        # CleanDesktop、NativeDock、DockProcess
│   ├── ProperBarCoreTests/       # Tiles、DockMotion、Bounces、Screens、Following、Fitting、DockTheme、NotificationMover
│   └── ProperBarFunctionalTests/ # 以 --demo 模式操作真正的 Dock（需手動執行）
├── scripts/
│   ├── env.sh                    # 挑選只用 Command Line Tools 也能編 SwiftUI @State 的 SDK
│   ├── test.sh                   # 帶 swift-testing 外掛路徑執行 swift test
│   ├── test-cli.sh               # 在暫時網域上跑 CLI 整合測試
│   ├── functional-test.sh        # Dock 功能測試（會移動滑鼠）
│   ├── build-app.sh              # build/Stilldesk.app 與 build/Stilldesk-0.2.0.zip
│   └── make-dmg.sh               # build/Stilldesk-<版本>.dmg
├── Resources/AppIcon.icns        # App 圖示
├── assets/brand/                 # README logo（淺色與深色）
├── docs/                         # screenshot.png、promo.png、dock/ 截圖
├── .github/workflows/ci.yml      # CI
├── AGENTS.md、llms.txt           # 給 AI 代理的說明
├── CHANGELOG.md、CONTRIBUTING.md
├── LICENSE                       # MIT，Stilldesk
└── LICENSES/ProperBar.txt        # MIT，ProperBar
```

## 8. 安裝與執行

需要 macOS 15（Sequoia）或以上版本。下面的 0.1.0 是最後支援 macOS 14 的版本，不含 Stilldesk Dock。

### 下載預先編譯的 App

1. 下載 [BareDesk-0.1.0.dmg](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg)。
2. 打開後，把 **BareDesk** 拖到 **Applications**。
3. 從「應用程式」開啟 BareDesk。它只出現在選單列，不會有視窗或 Dock 圖示。由於此 App 採 ad-hoc 簽章且未經 Apple 公證，第一次開啟時 macOS 可能會攔截，請至「**系統設定 > 隱私權與安全性**」點選「**強制打開**」。

### 自行編譯

需要 Swift 6（Xcode Command Line Tools：`xcode-select --install`）。

```bash
git clone https://github.com/chase5ws/stilldesk.git
cd stilldesk
bash scripts/build-app.sh      # build/Stilldesk.app 與 build/Stilldesk-0.2.0.zip
bash scripts/make-dmg.sh       # build/Stilldesk-0.2.0.dmg
bash scripts/build-dock-app.sh # 只要 Dock：~/Applications/Stilldesk Dock.app
```

`build-app.sh` 會先嘗試 Universal（arm64 + x86_64）release 編譯，失敗就改用本機架構。沒設 `STILLDESK_SIGN_IDENTITY` 時採 ad-hoc 簽章；ad-hoc 簽章每次編譯都不同，macOS 會連帶收回 App 的權限。

若要直接從 SwiftPM 編譯並執行 CLI：

```bash
swift build -c release
.build/release/stilldesk --help
```

### 還原方式

直接從選單列取消勾選，或執行：

```bash
stilldesk clean off
stilldesk dock show
```

如果在關閉功能前就移除了 Stilldesk，可手動還原 macOS 預設值：

```bash
defaults delete com.apple.WindowManager StandardHideDesktopIcons
defaults delete com.apple.WindowManager StandardHideWidgets
defaults delete com.apple.WindowManager StageManagerHideWidgets
defaults delete com.apple.dock autohide
defaults delete com.apple.dock autohide-delay
defaults delete com.apple.dock autohide-time-modifier
killall Dock
```

### 常見問題

**開啟 Clean Desktop 會刪除我的桌面檔案嗎？** 不會。它只調整 macOS 的顯示偏好設定，`~/Desktop` 內的檔案完全不會被移動或刪除。

**為什麼 Hide Dock 是用自動隱藏加超長延遲？** macOS 沒有提供真正關閉 Dock 的官方選項。`autohide` 加上 100000 秒延遲，日常使用時 Dock 不會彈出，也能乾淨還原。

**為什麼點擊桌布時圖示偶爾會暫時出現？** 在 macOS Sonoma 以上版本，「點一下桌布來顯示桌面」可能會在點擊桌布空白處時暫時顯示桌面項目。

**為什麼第一次打開會出現安全性警告？** Stilldesk 未經 Apple 公證（Notarization）。請至「**系統設定 > 隱私權與安全性**」點選「**強制打開**」。

## 9. 測試

```bash
swift build
./scripts/test.sh --skip ProperBarFunctionalTests   # 單元測試
bash scripts/test-cli.sh                            # CLI 整合測試
bash scripts/functional-test.sh                     # 選用：操作真正的 Dock
```

請用 `scripts/test.sh` 而不是直接 `swift test`：只裝 Command Line Tools 時，`scripts/env.sh` 會選一個能展開 SwiftUI `@State` 巨集的 SDK，並加上 swift-testing 外掛路徑。

| 測試組 | 數量 | 涵蓋 |
|---|---|---|
| `StilldeskCoreTests` | 21 | 乾淨桌面備份與還原（true、false、未設定）、重複開關、記住與套用桌布、隱藏／顯示 Dock 與重啟失敗、Dock 子程式開關、正常結束與當掉的差別、找不到執行檔 |
| `ProperBarCoreTests` | 71 | 圖示分組與排序、Dock 放大與動畫、彈跳、正在用的螢幕、視窗跟隨、視窗避讓、外觀檔解析與安全讀檔、通知位置 |
| `ProperBarFunctionalTests` | 4 | 啟動器、設定視窗保持在前、圖示邊距、顯示桌面角落（需要輔助使用權限；只有 `functional-test.sh` 會跑） |
| `scripts/test-cli.sh` | — | `--version`、`--help`、`status`、JSON 格式、`clean`／`dock` 來回切換、桌布錯誤、九種回傳 2 的用法錯誤 |

最近一次本機執行（2026-12-25）：92 個單元測試通過（21 + 71），`CLI tests passed.`；功能測試沒有執行。

測試絕不碰真正的設定：透過 `STILLDESK_WM_DOMAIN`、`STILLDESK_DOCK_DOMAIN`、`STILLDESK_STATE_SUITE` 使用暫時網域，也不執行 `killall Dock`。`functional-test.sh` 會移動滑鼠並短暫蓋住螢幕。

## 10. 部署與 CI/CD

```mermaid
flowchart LR
    DEV["git push 到 main<br/>或 pull request"] --> CI["GitHub Actions ci.yml<br/>macos-latest"]
    CI --> B["swift build"]
    B --> T["scripts/test.sh<br/>略過功能測試"]
    T --> CT["scripts/test-cli.sh"]
    CT --> P["build-app.sh + make-dmg.sh"]
    REL["手動建立 GitHub release"] --> DMG["BareDesk-0.1.0.dmg"]
    DMG --> USER["拖到應用程式"]
```

| Workflow | 觸發 | 步驟 |
|---|---|---|
| `.github/workflows/ci.yml` | 推送到 `main`、任何 pull request | 建置、單元測試（略過功能測試）、CLI 測試、打包 App 與 DMG；權限 `contents: read` |

Release 由人工在 GitHub 發布。目前只有 [v0.1.0](https://github.com/chase5ws/stilldesk/releases/tag/v0.1.0)（2026-12-23），附 `BareDesk-0.1.0.dmg`。CI 會建出 DMG，但不會上傳。

## 11. 安全與限制

- **只動標準設定鍵。** Stilldesk 只寫第 5 節列出的六個鍵和自己的狀態 suite，不刪除也不搬動檔案。
- **可還原。** 第一次修改前先備份，關閉時還原；原本沒設定的鍵會再刪掉。
- **不連網。** App 與 CLI 都不發出網路請求。
- **權限。** 乾淨桌面、隱藏 Dock、桌布都不需要權限。Stilldesk Dock 需要輔助使用權限才能列出並移動視窗、需要螢幕錄製才有縮圖；重新開機／關機／登出、深色模式與藍牙會用到 Apple Events 與藍牙（Info.plist 有說明文字）。
- **Dock 使用未公開 API。** 藍牙開關、螢幕亮度、視窗 id 查詢、鎖定螢幕、啟動跳動與隱藏 App 用到 macOS 私有符號，載入時有防護；若某項被移除，只有那項功能失效。
- **未經公證。** Release 是 ad-hoc 簽章，第一次開啟要手動允許。
- **重新啟動 Dock。** `dock hide` 與 `dock show` 會執行 `killall Dock`，讓 macOS 重新載入 Dock 設定。
- **無法保留螢幕空間。** macOS 沒有 API 讓第三方 Dock 保留螢幕空間；Stilldesk Dock 會把貼齊螢幕邊緣、蓋到它的視窗縮回來（讓放大的視窗避開工作列），但手動拖過去的視窗不會動。
- **需要 macOS 15 以上。** 目前的 `main` 需要 macOS 15；0.1.0 是最後支援 macOS 14 的版本。

Stilldesk 是獨立的開源專案，與 Apple、ProperBar 無關。

## 12. 開發方法與歷程

### 開發方法

- **為 AI 代理設計。** `AGENTS.md` 與 `llms.txt` 寫明建置、測試、CLI 與安全規則；CLI 的 JSON 狀態與結束代碼固定，代理可以先查再改。
- **先隔離再測試。** 所有偏好設定的寫入都經過 `PreferencesStore` 協定，測試用記憶體或暫時網域，不碰真正的系統。
- **沿用上游。** Stilldesk Dock 是 ProperBar（MIT）的程式碼，改名並擴充；授權原文保留在 `LICENSES/ProperBar.txt`，不修改。
- **小而可驗證的提交。** `main` 共 8 個 commit，作者都是 Chase Tseng，時間為 2026-12-23 至 2026-12-24。

### 時間軸

```mermaid
timeline
    title Stilldesk 開發歷程
    2026-12-23 : BareDesk 0.1.0 - StilldeskCore、選單列 App、CLI、測試、CI
               : DMG 安裝檔與專案網站
               : 發布 v0.1.0
    2026-12-24 : 連到 Stilldesk 網站
               : Stilldesk Dock - 一個 App、一組權限
               : 宣傳圖
```

### 關鍵決策

| 日期 | 決策 | 原因 | 影響 |
|---|---|---|---|
| 2026-12-23 | 選單列 App 與 CLI 用同一個執行檔（`c1d4538`） | 選單與腳本共用同一段程式和同一個狀態 suite | 不帶參數執行 `stilldesk` 就開選單 |
| 2026-12-23 | 用 `autohide` + 100000 秒延遲隱藏 Dock | macOS 沒有官方方式關掉 Dock（見 FAQ） | `dock show` 可完整還原 |
| 2026-12-23 | 每個網域都能用環境變數覆寫 | 測試絕不能改到真正的設定（`AGENTS.md`） | CI 與本機測試都安全 |
| 2026-12-24 | Stilldesk Dock 以子程式執行（`94fa826`） | macOS 把子程式的權限算在父程式上 | 整個 App 只要給一次輔助使用權限 |
| 2026-12-24 | 改為需要 macOS 15 與 Swift 6（`CHANGELOG.md`） | Dock 程式以 macOS 15 為目標 | 0.1.0 仍是最後支援 macOS 14 的版本 |

## 13. 術語表

| 術語 | 說明 |
|---|---|
| Clean Desktop（乾淨桌面） | 隱藏桌面圖示與小工具的模式 |
| `com.apple.WindowManager` | 控制桌面圖示、小工具與幕前調度的 macOS 偏好設定網域 |
| `com.apple.dock` | macOS Dock 的偏好設定網域 |
| 狀態 suite | `io.github.chase5ws.baredesk.state`，Stilldesk 存備份的地方 |
| `CFPreferences` | `defaults` 指令背後的 Core Foundation API |
| `SMAppService` | macOS 管理登入項目的 API |
| Stilldesk Dock | 可選用的替代 Dock，執行檔 `stilldesk-dock` |
| ProperBar | Stilldesk Dock 所依據的開源 macOS 工作列 |
| `--hosted` | 讓 Dock 跟著啟動它的 App 一起結束的參數 |
| 正在用的螢幕 | 游標停留的螢幕，會顯示完整 Dock |
| 暗掉的螢幕 | 睡眠中或列在 `darkScreens` 的螢幕；它的 App 會移到正在用的螢幕 |
| 輔助使用權限 | 讓 App 讀取並移動其他 App 視窗的 macOS 權限 |
| Ad-hoc 簽章 | 不用開發者憑證的程式碼簽章（`codesign --sign -`） |
| 公證（Notarization） | Apple 對 App Store 以外發布的 App 做的惡意程式檢查；Stilldesk 未經公證 |
| swift-testing | Swift 的 `import Testing` 測試框架 |

## 14. 版本、作者與授權

版本號為 `X.Y.Z`，記錄在 [更新紀錄](../CHANGELOG.md)。已發布：`0.1.0`（2026-12-23，macOS 14 以上）。`main` 上：`0.2.0`，尚未發布（加入 Stilldesk Dock，需要 macOS 15）。版本號寫在 `StilldeskInfo.version`、`scripts/build-app.sh` 與 `scripts/test-cli.sh`。

- 作者：Chase Tseng · https://chase5ws.com · GitHub [@chase5ws](https://github.com/chase5ws)
- 網站：https://chase5ws.com/os/stilldesk/
- 問題與回報：support@chase5ws.com，或開 issue／PR（[CONTRIBUTING.md](../CONTRIBUTING.md)）
- 授權：[MIT](../LICENSE)。Stilldesk Dock 含有 Manuel Landreau 的 ProperBar 程式碼，同為 MIT：[LICENSES/ProperBar.txt](../LICENSES/ProperBar.txt)。
