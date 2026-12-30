# 決策日誌 (DECISIONS.md)

記錄本維護 fork 的架構取捨、長期方針與審查紀錄。

## 2026-09-12：初始化 Windows-first 維護型 Fork

- **背景**：原專案 [`doggy8088/codex-reset-checker`](https://github.com/doggy8088/codex-reset-checker) 由 Will 保哥維護，提供查詢 Codex/ChatGPT 額度、手動重置時程與觸發重置之 CLI 工具（npm 套件 `@willh/codex-reset-checker`）。
- **決策**：
  1. 建立 Windows 11 原生維護 Fork，提供繁體中文主入口與英文鏡像。
  2. 移植標準維護骨架：建立 Windows 專用門禁 `dev_check.ps1` 與 `bootstrap_dev.ps1`。
  3. 實施硬閘門：設定 `gh repo set-default SanHsien/codex-reset-checker` 並建立 `.cursor/rules/no-upstream-pr.mdc`。
  4. 鎖定上游基準水位：
     - Commit 水位：`76dbb0b2ce3def7e9c5832135d1c84382ea2499c`（短 SHA `76dbb0b`，v1.0.1）
     - PR 水位：`4`
     - Issue 水位：`0`
     - 審查日期：`2026-09-12`
  5. 安全隔離：硬化 `.github/workflows/ci.yml`，避免在 fork 上觸發向 npm publish 或誤建立 Release。
  6. 清理遠端分支：移除 `origin` 上的過期分支 `doggy8088-initialize-design-context`，僅保留 `main` 分支。

## 2026-09-12：上游 PR #4 與特徵分支評估

- **上游分支 `doggy8088-initialize-design-context` 評估**：
  - 分支核心提交 `dfec056`（產品首頁）已在 2026-07-14 併入 `main`（提交 `49ab833`），僅差上游主動清理的 `.now.json`。
  - **結論**：不引進，維持上游 `main` 為唯一追蹤分支。
- **上游 PR #4 評估**：
  - PR `#4`（`feat(ics): 支援手動重置額度複選與 iCalendar 匯出`）由作者 Benknightdark 於 2026-07-26 自行關閉（CLOSED）並刪除分支。
  - 評估：該功能引入本機磁碟寫入 `.ics` 檔案與開啟資料夾行為，違反專案「唯讀查詢、不修改任何本機檔案」之核心安全政策；且其 base 停留於舊版 0.6.x，與 1.0.1 現行架構大幅脫節。
  - **結論**：不予引進，維持現狀並鎖定水位至 #4。

## 2026-09-12：標籤精簡與代碼缺陷修復

- **標籤清理**：刪除遠端 `origin` 與本機 24 個過期 tags（`v0.1.0` ~ `v1.0.0`），僅保留最新正式版本標籤 `v1.0.1`。
- **缺陷修復 (R-04)**：修復 `bin/codex-reset-checker.js` 跨 chunk 多位元組 UTF-8 字元截斷問題，以 `Buffer.concat(chunks).toString('utf8')` 保證資料流完整。
- **相容性修復 (R-05)**：修復 `scripts/check-codex-rate-limit.ps1` 在現代 PowerShell 7+ (pwsh) 下未能解析 HTTP 狀態碼之問題。

## 2026-09-30：上游審查 86ecbda、b04cae6（v1.0.2）

- **範圍**：2 個 commit、0 個新 PR（水位 #4）、0 個新 issue（水位 #0）。
- `86ecbda`（續約時間因 Cloudflare 阻擋顯示 N/A）：**採用**。歷史無共同祖先，以 `git apply` 套用上游
  `bin/codex-reset-checker.js` 與 `test/codex-reset-checker.test.js` 的 diff（乾淨套用，不與本 fork 的
  R-04 UTF-8 chunk 修正重疊）：帳號狀態請求遇 403 重試一次（沿用 TLS session），並改讀 id_token 的
  `chatgpt_subscription_active_until` 作為備援。仍為唯讀查詢，未新增本機寫入；fork gate 涵蓋新增測試。
- `b04cae6`（release 1.0.2：CHANGELOG、package 版本、首頁版號）：not-applicable，版本識別屬上游；本 fork
  不轉載上游版號。
- 基準推進到 `b04cae63eb4dffddfe26da015b716a34bdf5e9a3`（v1.0.2）。

## 2026-10-25：上游複查、依賴新鮮度與上游檢查假綠

- **上游範圍**：`upstream/main` 仍停在 `b04cae6`（v1.0.2），無新 commit；`refs/pull/*` 最高 `#4`（已審）；
  手動觸發 Upstream check（`--state all` 查 PR／issue）通過，無高於水位的項目。分支
  `doggy8088-initialize-design-context` 仍為 `dfec056`，維持 2026-09-12「不引進」結論。水位不變，僅推進審查日期。
- **ruff 0.17 暫緩（deferral）**：PyPI 最新 `ruff 0.17.2`，以 0.17.2 實跑 `ruff check --select E9,F tools` 與
  `tools/tests` 全綠。`>=0.16` 已涵蓋 0.17，下限是相容承諾不是靜音鍵，不提高；記入
  `.github/dependency-deferrals.json`（`deferredLatest: 0.17`）。**觸發條件**：PyPI 出現 0.18 時自動失效、重新審查。
- **上游檢查假綠修正**：`check_upstream_updates.py --strict` 在 `gh` 無法查詢 PR／issue 時原本回 0，
  排程會在沒審 ticket 的情況下顯示綠燈。改為查不到即視為待處理（回 1），報告仍標示 `Not checked`。
- **刻意不做**：workflow 的 action 釘選方式不一致（`codeql`／`dependency-freshness` 釘 SHA，其餘用 tag）。
  統一釘 SHA 屬跨檔慣例變更，交維護者決定；Dependabot 已涵蓋 github-actions。
  **觸發條件**：維護者同意，或出現 tag 被改寫的供應鏈事件。

## 2026-11-02：不在 fork 發佈 GitHub Pages

- **問題**：`Publish GitHub Pages`（run 39045986830，2026-10-17）在 `actions/configure-pages` 失敗，
  因為本 repo 沒在 Settings 啟用 Pages（`gh api repos/SanHsien/codex-reset-checker/pages` 回 404）。
  workflow 只在 `public/**` 有改動時觸發，同步上游的網站改動時會再紅。
- **決定**：不啟用。`public/` 是上游作者的介紹頁，在本 fork 名下重新發佈沒有用途，還會讓人以為是另一個官方站點。
- **做法**：`.github/workflows/pages.yml` 的 `build` job 加 `if: github.repository == 'doggy8088/codex-reset-checker'`，
  在 fork 上跳過，`deploy` 因 `needs: build` 一併跳過。不刪 workflow：它來自上游 PR #1、#2（見 `docs/UPSTREAM.md`），
  刪除會讓之後同步上游時衝突；一行條件的衝突面最小。
- **發版技能不適用的步驟**：`.agents/skills/bump-and-release/SKILL.md` 第 57、59、69 行要追蹤 Pages run、
  以 Pages 部署成功為完成條件。在本 fork，發版改 `public/index.html` 觸發的 Pages run 顯示 skipped 是預期結果，
  不是失敗，不要因此去「處理 Pages」。SKILL.md 與上游相同，為了同步不衝突而不改。
- **觸發條件**：維護者要在本 fork 發佈自己的網站時，移除該條件並在 Settings → Pages 把 Source 設為 GitHub Actions。

## 2026-11-07：離開 GitHub fork 網路（已執行）

- **判準**：維護者 2026-11-07 定的：與上游差異大、本線有獨有功能、已分叉獨立發展，就可以脫離；與上游有沒有共用歷史、上游活不活躍都不列入（repo-fleet-ops `docs/PLAYBOOK.md` §9）。
- **本線的獨有功能**：系統匣小工具、一鍵安裝／移除、獨立執行檔、Scoop manifest，release 走到 v1.1.1（上游 v1.0.2）。
- **決定**：建議在 Settings → General → Danger Zone 按 Leave fork network（https://github.com/SanHsien/codex-reset-checker/settings）。不可逆，由維護者本人按。
- **來源 credit 不靠 fork 標示**：README 開頭、`NOTICE.md`、`FORK.md` 都寫明 fork 自 [`doggy8088/codex-reset-checker`](https://github.com/doggy8088/codex-reset-checker) 與授權，脫離後原樣保留。
- **上游追蹤照舊**：`tools/upstream_baseline.json` 與 `Upstream check` workflow 不依賴 fork 標示；repo-fleet-ops 的 `audit` 認水位檔，換台電腦重新 clone 也照樣要求上游檢查。
- **會遺失**：GitHub 文件說不保留 issue、PR、wiki、star、watcher。2026-11-07 查：PR 1 筆（已結束）、star 0、wiki 沒有內容。release `v1.1.1` 是否保留文件沒寫，資產與說明已備份到維護者的 `OneDrive\文件\電腦維護\2026-11 fork 脫離前 release 備份\`（雜湊已核對）。
- **結果**：維護者 2026-11-07 已按。驗收：`gh api repos/SanHsien/codex-reset-checker --jq .fork` 回 `false`、`parent` 為空；PR 1 筆、release v1.1.1（5 個資產）都還在（GitHub 文件說 PR 不保留，實際保留）；Dependabot 告警與 Actions 照常；分支保護仍在；repo-fleet-ops `audit` 0 缺口。

## 2026-11-08：安裝與移除路徑的真實驗收列為近期（在 Windows Sandbox 裡跑）

- **背景**：路線圖近期列要求在隔離使用者環境跑真實安裝／解除安裝。`scripts/install.ps1` 用 `[Environment]::SetEnvironmentVariable("Path", ..., User)` 寫 HKCU 並在開始功能表建立資料夾；`scripts/uninstall.ps1` 反向移除。這兩者無法用 `-InstallDir` 重導，在日常使用者環境跑會改到維護者的實際 PATH。
- **決定**：不在日常使用者環境跑，改在 Windows Sandbox 裡跑，列在 `ROADMAP.md` 近期；Sandbox 內的操作由 Claude 主 session 以 agent-desktop 代做，不留給維護者。純函式與解析的回歸測試已存在於 `tools/tests/test_windows_scripts.py`，不重複。
- **環境實查（2026-11-08）**：`C:\Windows\System32\WindowsSandbox.exe` 與 `WindowsSandboxClient.exe` 存在；Hyper-V 相關服務（`vmcompute`、`hvhost`、`CmService`）執行中。Sandbox 功能是否已啟用未能證實：`Get-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM` 需要系統管理員權限，非提升身分被拒；元件存放區裡該功能的主套件狀態為 Staged（語言套件為 Installed）。因此第一步是確認功能狀態，若未啟用由維護者以系統管理員啟用並重新開機，這是唯一留給人的關卡。
- **後續**：驗收通過後把結果寫回 `REVIEW.md`；它同時是中期「發布包含 Windows 修正的執行檔」的前提之一。

## 2026-12-26：CI 只在 Windows 跑

維護者只使用 Windows（2026-12-22 決定不維護 macOS 與 Linux）。Ubuntu 的 Node.js 14～24 測試矩陣已移除，保留 Windows gate（Node.js 22）；同步上游時不要帶回來。只在上游執行的發布工作不動。

**重審條件**：要在 Linux 或 macOS 上實際使用時。

## 2026-12-29：採用上游 1.1.0（`b04cae6..502c79e`，3 筆）

- 一次查詢或監看多個 `auth.json`、標頭與 JSON 顯示隱碼信箱、`--show-email`：全部採用，連同上游測試。
- 保留本 fork 的 `--gui`、`--tray`、`--hold` 與版本號（1.1.1 之後）。`--hold` 與多路徑可以一起用：先設定失敗的結束碼，再等待按鍵。
- 系統匣仍只查一個登入檔；單一路徑的 JSON 仍是單一物件，欄位只增不減，所以系統匣不用改。
- 還沒發布新版，內容列在 `CHANGELOG.md` 的 Unreleased。

## 2026-12-30：減少不必要的 Actions 執行

維護者有其他 repo 因為推送時執行太多流程而被 GitHub 停用 Actions。本 repo 改為：只改維護紀錄的推送不跑 CI，只改文件的推送不跑 CodeQL。PR、排程與手動執行不變，所以必過檢查不受影響。維護紀錄的連結由推送前的本機檢查把關。

**重審條件**：文件類修改弄壞檢查卻沒被發現時。
