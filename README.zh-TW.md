# Stilldesk

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/brand/logo-dark.png"><img src="assets/brand/logo.png" width="128" alt="Stilldesk logo"></picture></p>

每個 Mac 螢幕都有乾淨的桌面、更好用的 Dock，通知也出現在你要的螢幕。選單列 App 加 CLI，免費開源。

![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white) ![macOS](https://img.shields.io/badge/macOS-15%2B-000000?logo=apple&logoColor=white) [![CI](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml/badge.svg)](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/chase5ws/stilldesk)](https://github.com/chase5ws/stilldesk/releases) ![Dependencies](https://img.shields.io/badge/dependencies-0-brightgreen) ![License](https://img.shields.io/badge/license-MIT-blue)

[English](README.md) · **繁體中文** · [網站](https://chase5ws.com/os/stilldesk/) · [下載 0.1.0（.dmg）](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg) · [技術文件](docs/TECHNICAL.zh-TW.md) · [更新紀錄](CHANGELOG.md) · [給 AI 代理](AGENTS.md) · 作者網站：https://chase5ws.com

> Stilldesk 在 2026-12-25 以前叫 BareDesk。原本的設定會沿用；0.1.0 的下載檔還是舊名字。

## 1. 這是什麼

Mac 接了好幾個螢幕時，每個螢幕都被桌面圖示和小工具塞滿，而 macOS 的 Dock 一次只出現在一個螢幕。想關掉圖示和小工具得自己翻 `defaults` 設定鍵，之後要還原成原本的值也很容易弄錯。

Stilldesk 是一個 Swift 執行檔，同時是選單列 App 和 CLI。它切換 macOS 用來隱藏桌面圖示、小工具與 Dock 的偏好設定鍵，改之前先備份原本的值，關閉功能時再還原。App 裡另外附 **Stilldesk Dock**：可選用、每個螢幕都有的替代 Dock，以 [ProperBar](https://github.com/manuelLandreau/proper-bar)（MIT）為基礎。

0.1.0 於 2026-12-23 發布；0.2.0（含 Stilldesk Dock）已在 `main`，尚未發布。

![Stilldesk](docs/screenshot.png)

![Stilldesk Dock](docs/dock/dock.png)

## 2. 功能

| 功能 | 怎麼用 |
|---|---|
| 乾淨桌面（Clean Desktop） | 選單列開關或 `stilldesk clean on`：隱藏所有螢幕的桌面圖示與小工具；`clean off` 還原原本的值 |
| 隱藏 Dock（Hide Dock） | 選單列開關或 `stilldesk dock hide`：讓 macOS Dock 不再出現；`dock show` 還原 |
| Stilldesk Dock | 在選單列打開：正在用的螢幕顯示完整 Dock，其他螢幕列出視窗在那裡的 App |
| 視窗跟著點擊過來 | 在一個螢幕點 Dock 圖示，會把該 App 在另一個螢幕的視窗滑過來（需要輔助使用權限，可關閉） |
| 通知移到指定螢幕 | 在 Dock 的設定裡打開：macOS 通知出現在正在用的螢幕或你選的螢幕（預設關閉） |
| 桌布記憶 | `stilldesk wallpaper remember` 記住每個螢幕的桌布；`wallpaper set <路徑>` 把一張圖套用到所有螢幕 |
| 腳本 | `stilldesk status --json` 輸出固定格式的 JSON，腳本和 AI 代理可以先查狀態 |
| 登入時啟動 | 選單裡的選用登入項目 |
| 語言 | Dock 的介面跟著系統語言（英文與繁體中文） |

## 3. 快速啟動

編譯 `main` 需要 macOS 15（Sequoia）以上。下面的 0.1.0 下載檔是最後支援 macOS 14 的版本，不含 Stilldesk Dock。

**下載預先編譯的 App**

1. 下載 [BareDesk-0.1.0.dmg](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg)。
2. 打開後把 **BareDesk** 拖到 **Applications**。
3. 從「應用程式」打開 BareDesk。它在選單列，不會有視窗或 Dock 圖示。

**自行編譯**（Swift 6，Xcode Command Line Tools：`xcode-select --install`）

```bash
git clone https://github.com/chase5ws/stilldesk.git
cd stilldesk
bash scripts/build-app.sh      # build/Stilldesk.app 與 build/Stilldesk-0.2.0.zip
bash scripts/make-dmg.sh       # build/Stilldesk-0.2.0.dmg
```

**使用 CLI**

```bash
stilldesk status --json
stilldesk clean on
stilldesk clean off
stilldesk dock hide
stilldesk dock show
```

| 狀況 | 處理 |
|---|---|
| macOS 擋下第一次開啟 | App 是 ad-hoc 簽章、未經公證：到「系統設定 > 隱私權與安全性」按「強制打開」 |
| Stilldesk Dock 無法列出或移動視窗 | 在「系統設定 > 隱私權與安全性 > 輔助使用」允許 **Stilldesk**（要視窗縮圖再允許「螢幕錄製」） |
| 點桌布時圖示暫時出現 | macOS Sonoma 以上的「點一下桌布來顯示桌面」可能會暫時顯示桌面項目 |
| 還沒關閉功能就移除了 App | 執行[技術文件](docs/TECHNICAL.zh-TW.md)「還原方式」裡的 `defaults delete` 指令 |

開發：

```bash
swift build
./scripts/test.sh --skip ProperBarFunctionalTests   # 單元測試
bash scripts/test-cli.sh                            # CLI 整合測試
```

請用 `scripts/test.sh`，不要直接跑 `swift test`。環境變數都是選用的：

| 變數 | 用途 |
|---|---|
| `STILLDESK_WM_DOMAIN`、`STILLDESK_DOCK_DOMAIN`、`STILLDESK_STATE_SUITE` | 改用其他偏好設定網域，測試不會碰到真正的設定 |
| `STILLDESK_SIGN_IDENTITY`、`STILLDESK_KEYCHAIN` | `scripts/build-app.sh` 的簽章身分，以及存放它的鑰匙圈 |

## 4. 系統架構

```mermaid
flowchart LR
    U["使用者、腳本或 AI 代理"] --> MB["選單列 App"]
    U --> CLI["CLI"]
    MB --> CORE["StilldeskCore<br/>備份、設定、還原"]
    CLI --> CORE
    CORE --> PREF[("macOS 偏好設定<br/>WindowManager、Dock")]
    CORE --> ST[("狀態 suite<br/>原本的值")]
    CORE -->|"以子程式啟動"| DOCK["Stilldesk Dock"]
```

| 元件 | 職責 |
|---|---|
| `Sources/stilldesk/` | 同一個執行檔：不帶參數是選單列 App，帶子指令是 CLI |
| `Sources/StilldeskCore/` | 備份並設定偏好設定鍵、記住桌布、啟動與停止 Dock 子程式 |
| 狀態 suite `io.github.chase5ws.baredesk.state` | 原本的值、桌布路徑、Dock 是否要啟動；App 與 CLI 共用 |
| `Sources/ProperBar/`、`Sources/ProperBarCore/` | Stilldesk Dock（`stilldesk-dock`）與它有測試的邏輯 |

沒有伺服器，也不發出網路請求。完整元件圖、流程循序圖、偏好設定鍵與 CI 流程在[技術文件](docs/TECHNICAL.zh-TW.md)。

## 5. 安全與限制

- **可還原，只動標準設定鍵。** Stilldesk 只寫六個 macOS 偏好設定鍵和自己的狀態 suite；修改前先備份，關閉時還原。不刪除也不搬動檔案，也不發出網路請求。
- **權限。** 乾淨桌面、隱藏 Dock、桌布都不需要權限。Stilldesk Dock 需要輔助使用權限才能列出並移動視窗、需要螢幕錄製才有縮圖。
- **Dock 使用未公開 API。** 藍牙開關、螢幕亮度、視窗查詢與鎖定螢幕用到 macOS 私有 API；若未來某項被移除，只有那項功能失效。
- **未經公證。** Release 是 ad-hoc 簽章，第一次開啟要手動允許。`dock hide` 與 `dock show` 會執行 `killall Dock`，讓 macOS 重新載入 Dock 設定。
- **無法保留螢幕空間。** macOS 沒有 API 讓第三方 Dock 保留螢幕空間；手動拖到它底下的視窗不會動。

Stilldesk 是獨立的開源專案，與 Apple、ProperBar 無關。Stilldesk Dock 以 Manuel Landreau 的 [ProperBar](https://github.com/manuelLandreau/proper-bar) 為基礎（MIT，[LICENSES/ProperBar.txt](LICENSES/ProperBar.txt)）。完整清單見[技術文件第 11 節](docs/TECHNICAL.zh-TW.md)。

## 6. 決策樹

每做一個決策就在這棵樹加一個節點：實線是採用的做法，虛線是放棄的做法。

```mermaid
flowchart TD
    G(["目標：每個螢幕都有乾淨桌面，而且容易還原"]) --> D1{{"2026-12-23 App 還是 CLI？"}}
    D1 -->|"採用"| A1["同一個執行檔，共用一個狀態 suite"]
    A1 --> D2{{"2026-12-23 怎麼隱藏 Dock？"}}
    D2 -->|"採用"| A2["autohide 加 100000 秒延遲"]
    D2 -.->|"放棄"| X2["關掉 Dock：沒有官方方式"]
    A2 --> D3{{"2026-12-23 測試怎麼保持安全？"}}
    D3 -->|"採用"| A3["每個網域都能用環境變數覆寫"]
    A3 --> D4{{"2026-12-24 Dock 怎麼出貨？"}}
    D4 -->|"採用"| A4["App 的子程式，以 ProperBar 為基礎"]
    A4 --> D5{{"2026-12-24 支援哪個 macOS？"}}
    D5 -->|"採用"| A5["macOS 15 與 Swift 6"]
    D5 -.->|"放棄"| X5["macOS 14：0.1.0 是最後一版"]
    A5 --> D6{{"2026-12-25 一個專案還是兩個？"}}
    D6 -->|"採用"| A6["改名 Stilldesk，併入 notify-mover"]
    D6 -.->|"停用"| X6["獨立的 notify-mover repo"]
```

| 日期 | 決策 | 原因 |
|---|---|---|
| 2026-12-23 | 選單列 App 與 CLI 用同一個執行檔（`c1d4538`） | 選單與腳本共用同一段程式和同一個狀態 suite |
| 2026-12-23 | 用 `autohide` 加 100000 秒延遲隱藏 Dock | macOS 沒有官方方式關掉 Dock；這樣可完整還原 |
| 2026-12-23 | 每個偏好設定網域都能用環境變數覆寫 | 測試絕不能改到真正的設定（`AGENTS.md`） |
| 2026-12-24 | Stilldesk Dock 以子程式執行（`94fa826`） | macOS 把子程式的權限算在父程式上，整個 App 只要給一次輔助使用權限 |
| 2026-12-24 | 需要 macOS 15 與 Swift 6（`CHANGELOG.md`） | Dock 的程式以 macOS 15 為目標 |
| 2026-12-25 | BareDesk 改名 Stilldesk 並併入 notify-mover（`f2f445a`、`d62713c`） | Commit 只記錄改動 |

## 7. 作者與授權

<p align="center"><a href="https://chase5ws.com"><img src="https://chase5ws.com/assets/brand/author-card.png" width="640" alt="Chase Tseng, Product-minded Software Engineer. Website chase5ws.com, email support@chase5ws.com, LinkedIn linkedin.com/in/chase5ws, GitHub github.com/chase5ws"></a></p>

<p align="center"><sub>授權：MIT（<a href="LICENSE">LICENSE</a>）。Stilldesk Dock 含 Manuel Landreau 的 ProperBar 程式碼，同為 MIT（<a href="LICENSES/ProperBar.txt">LICENSES/ProperBar.txt</a>）</sub></p>
