# 車用歌詞（自用 iOS CarPlay 歌詞 App）

自己用的 iOS App：讀 Spotify 正在播放的歌曲，向 LRCLIB 抓同步歌詞，
用 **Live Activity（即時動態）** 顯示當前句與下一句。
iOS 26 會把即時動態與小工具顯示到 **CarPlay** 畫面，所以歌詞能出現在車機上。

> ⚠️ 誠實聲明：本專案**未在真機驗證**（開發環境沒有 Mac 與 iPhone），
> 程式碼是依 Apple / Spotify / LRCLIB 文件撰寫，第一次編譯或安裝可能需要修小問題。
> LRCLIB 是社群歌詞資料庫，**華語歌曲覆蓋不完整**，有些歌抓不到同步歌詞是正常的。
> 開車請勿盯著歌詞看，副駕或停車時再看。

## 你需要準備

- iPhone 已升級 **iOS 26**（CarPlay 顯示即時動態／小工具的前提）
- Windows 電腦（不需要 Mac）
- GitHub 帳號（免費）
- Spotify 帳號（免費帳號即可，見下方說明）
- 一個**備用 Apple ID**（簽名安裝用，不要用主帳號，理由見下方）

## 流程總覽

```
GitHub Actions（macOS 雲端）編譯 unsigned IPA
        ↓ 下載
Windows 用 SideStore / AltStore 以免費 Apple ID 簽名
        ↓ 安裝
iPhone 上登入 Spotify → 開始監測 → 開始即時動態 → 連 CarPlay 看歌詞
        ↓
每 7 天續簽一次（免費簽名限制）
```

---

## 第一步：建立 Spotify App，取得 Client ID

App 用 Spotify Web API 讀「目前播放」，需要你自己的 Client ID（免費，不需要 client secret）。

1. 用瀏覽器打開 <https://developer.spotify.com/dashboard>，用你的 Spotify 帳號登入。
2. 點 **Create app**。
3. App name 隨意（例如 `CarPlayLyrics`），App description 隨意填一句。
4. **Redirect URI** 填：`carplaylyrics://callback`，按 **Add** 加入。
   - 這一步最容易錯：必須一字不差，包含 `carplaylyrics://`。
5. 勾選同意條款，點 **Save**。
6. 進入剛建立的 App，複製 **Client ID**（一串英數字），等一下貼到手機 App 裡。

說明：

- 登入方式是 Authorization Code + PKCE，**不需要 client secret**，也不要把 secret 貼到任何地方。
- App 只要求兩個唯讀權限：`user-read-currently-playing`、`user-read-playback-state`。
- **Spotify 免費帳號也能讀 currently-playing**（讀播放狀態不需 Premium；Premium 限制的是控制播放等功能）。
  本專案未實測免費帳號，若你的帳號讀不到，請回報狀況再調整。
- 新建立的 Spotify App 預設是 Development Mode，只能給你自己（App 擁有者）使用，自用剛好。
- Client ID 存在手機 App 的 UserDefaults；登入 token 也存在 UserDefaults（自用版取捨，
  不是 Keychain 等級的保護）。手機不要借給不信任的人，也不要把 Client ID 貼給別人。

## 第二步：把專案放上 GitHub

1. 到 <https://github.com> 註冊／登入（免費）。
2. 右上角 **+ → New repository**，取個名字（例如 `carplay-lyrics-app`），選 **Public**。
   - 公開 repo 的 GitHub Actions macOS 編譯分鐘數免費；私有 repo 有免費額度上限，macOS 計費倍率較高。
   - 專案裡沒有任何帳號密碼或金鑰，公開沒關係（Client ID 是你在手機上貼的，不在程式碼裡）。
3. 把本專案所有檔案上傳到 repo：
   - 簡單做法：在 repo 頁面 **Add file → Upload files**，把解壓後的全部檔案拖進去（含 `.github` 資料夾）。
     注意瀏覽器上傳有時會漏掉以 `.` 開頭的資料夾；若 `.github/workflows/build.yml` 沒上去，
     用 **Add file → Create new file**，檔名填 `.github/workflows/build.yml`，把內容貼上。
   - 熟 Git 的話用 `git push` 也可以。

### 上傳前可改（建議）

- `project.yml` 裡的 bundle id `com.example.carplaylyrics` 改成你自己的，
  例如 `com.你的英文名.carplaylyrics`；App Group `group.com.example.carplaylyrics` 跟著改，
  並同步修改 `Shared/SharedStore.swift` 裡的 `appGroupID` 字串。
- 不改也能裝，但若別人也用同一個 bundle id 簽名，可能互相衝突，改掉比較保險。

## 第三步：雲端編譯

1. 在 repo 頁面點 **Actions** 分頁。
2. 左側選 **Build unsigned IPA**，右側 **Run workflow → Run workflow**。
3. 等幾分鐘，綠色勾勾代表成功。
4. 點進該次執行紀錄，底部 **Artifacts** 下載 `CarPlayLyrics-unsigned-ipa`，解壓得到
   `CarPlayLyrics-unsigned.ipa`。

編譯失敗時，先看 Actions log 的紅字錯誤；常見是 runner 標籤或 Xcode 版本問題：
`build.yml` 用 `macos-26` runner，若你的帳號沒有此標籤，改成 `macos-latest`
並確認 log 裡的 iOS SDK 版本是 26。

## 第四步：Windows 簽名安裝（SideStore / AltStore）

免費 Apple ID 簽的 App 只有 **7 天**有效期、同時最多 3 個自簽 App，到期要續簽。

建議用**備用 Apple ID**：簽名工具會要求登入 Apple ID 並與 Apple 伺服器通訊，
用備用帳號可降低主帳號被風控或外洩的風險。備用帳號先在 iPhone 上登入過一次完成驗證會比較順。

### 選項 A：SideStore（可不靠電腦續簽，推薦）

1. 依官網 <https://sidestore.io> 的 Windows 安裝教學，在電腦上安裝 SideStore 的安裝工具，
   把 SideStore 裝到 iPhone（過程需 USB 連接與登入備用 Apple ID）。
2. 把 `CarPlayLyrics-unsigned.ipa` 傳到 iPhone（雲端硬碟、LINE 傳給自己、或本機 HTTP 都可）。
3. 在 iPhone 用 SideStore 打開該 IPA，點安裝，等簽名完成。
4. 到「設定 → 一般 → VPN 與裝置管理」，信任你的開發者描述檔。
5. 設定 SideStore 的自動刷新（需安裝它提供的本機 VPN 描述檔），之後每 7 天會自動續簽；
   自動刷新偶爾失效，記得偶爾打開 SideStore 手動點刷新。

### 選項 B：AltStore

1. 依官網 <https://altstore.io> 在 Windows 安裝 AltServer（需先裝 iTunes／Apple Devices 提供的驅動）。
2. USB 連接 iPhone，用 AltServer 把 AltStore 裝到手機（登入備用 Apple ID）。
3. 在 AltStore 裡加入 `CarPlayLyrics-unsigned.ipa` 安裝，並信任描述檔（同上）。
4. 續簽：AltStore 會在手機與電腦同 Wi-Fi、AltServer 開著時自動刷新；或每週手動刷新一次。

> 簽名工具與流程會隨版本變動，請以 SideStore / AltStore 官網最新教學為準。

## 第五步：手機設定與使用

1. 打開「車用歌詞」App，把第一步複製的 **Client ID** 貼到 Spotify 設定欄位。
2. 點 **登入 Spotify**，在跳出的網頁登入並同意授權（只有讀播放狀態兩個權限）。
3. 先在 Spotify App 播一首歌，回到本 App 點 **開始監測**，
   確認歌名與歌詞有出現（抓不到歌詞的歌會顯示提示，換一首熱門歌試）。
4. 點 **開始即時動態**，鎖定畫面應出現歌詞卡片。
5. 開啟更頻繁更新（重要，否則歌詞會停住）：
   「設定 → 車用歌詞 → 即時動態」開啟，並打開 **更頻繁更新**。
6. 連上 CarPlay，歌詞即時動態會出現在車機儀表板。
7. 小工具（輔助）：「設定 → 一般 → CarPlay → 你的車 → 小工具 → 加入小工具 → 車用歌詞」。
   小工具更新受系統額度限制，無法逐句同步，即時顯示以即時動態為主。

日常使用順序建議：上車前先開始監測＋即時動態，再連 CarPlay 出發。

## 7 天續簽

- SideStore：設定好自動刷新後多半不用管；若 App 打不開，打開 SideStore 手動刷新。
- AltStore：每週讓手機與開著 AltServer 的電腦在同一 Wi-Fi，或手動刷新。
- 過期沒續簽只是 App 打不開，資料還在，續簽後就能繼續用（Spotify 登入可能要重登）。

## 常見失敗排查

### 編譯失敗（Actions 紅字）

- `macos-26` runner 不存在：把 `build.yml` 的 `runs-on` 改 `macos-latest`。
- XcodeGen 或 Swift 編譯錯誤：看 log 第一個 `error:`，多半是檔案上傳不齊（檢查 repo 裡
  `App/`、`Widget/`、`Shared/` 是否都有檔案）。

### 簽名／安裝失敗

- **App Group 相關錯誤**（entitlements、provisioning 失敗）：免費簽名可能不支援 App Group。
  解法：編輯 `project.yml`，移除兩個 target 的 `entitlements` 區塊與
  `CODE_SIGN_ENTITLEMENTS` 設定，重新編譯安裝。
  代價是小工具讀不到共享資料（會顯示提示），**Live Activity 不受影響**，車上看歌詞照常。
- Apple ID 登入被擋、連續失敗：等一段時間再試，確認備用帳號能正常登入 iCloud，
  雙重認證碼輸入正確。
- 已達 3 個自簽 App 上限：刪掉不用的自簽 App 再裝。

### 登入 Spotify 失敗

- 回呼錯誤／`redirect_uri` 不符：回 Spotify 後台檢查 Redirect URI 是否 exactly
  `carplaylyrics://callback`，改完要按 Save。
- Client ID 貼錯：重新複製貼上，前後不要有空白。
- 授權後讀不到播放（401）：在 App 登出後重新登入。

### 抓不到歌詞

- LRCLIB 華語歌覆蓋不完整是已知限制；先用熱門英文歌確認流程正常。
- 歌名帶有 `(feat. ...)`、Live 版、Remix 等版本差異會影響比對。
- 顯示「抓不到同步歌詞」但歌曲有播，代表流程正常、只是資料庫沒有。

### Live Activity 不更新／歌詞停住

- 確認「更頻繁更新」已開（第五步第 5 點），這是最常見原因。
- App 被系統關閉後更新會停止；出發前重新打開 App 開始監測與即時動態。
- iPhone 需 iOS 26，CarPlay 才顯示即時動態；舊版只會出現在鎖定畫面。
- 歌詞慢半句：Spotify 輪詢約 4 秒一次、本機插值推算，屬正常誤差範圍。

### CarPlay 上看不到

- 先確認鎖定畫面有歌詞即時動態；鎖定畫面沒有，車機也不會有。
- CarPlay 儀表板版面由車機決定，有些車機即時動態位置較小或需切到儀表板頁。
- 小工具要另外加入（第五步第 7 點），且更新較慢。

## 專案結構

```
project.yml                  XcodeGen 專案定義（不要手寫 .xcodeproj）
App/
  CarPlayLyricsApp.swift     App 入口
  ContentView.swift          主畫面（繁體中文 UI）
  SpotifyAuth.swift          PKCE 登入、token 刷新
  SpotifyAPI.swift           currently-playing 輪詢資料
  PlaybackMonitor.swift      輪詢＋進度插值＋歌詞行更新
  LyricsService.swift        LRCLIB 抓歌詞＋LRC 解析
  LiveActivityManager.swift  Live Activity 開始/更新/停止
Widget/
  LyricsWidgetBundle.swift   Widget + Live Activity 入口
  LyricsLiveActivity.swift   即時動態畫面（鎖定畫面/動態島/CarPlay）
  LyricsWidget.swift         systemSmall 小工具
Shared/
  LyricsActivityAttributes.swift  Live Activity 資料定義（共用）
  SharedStore.swift               App Group 共享資料（共用）
.github/workflows/build.yml  GitHub Actions 無簽名編譯
```

## 已知限制

- 未在真機驗證；第一次編譯／安裝可能需修小問題。
- 只支援 Spotify（不支援 Apple Music / YouTube Music）。
- 歌詞來源 LRCLIB，華語覆蓋不完整，時間軸品質不一。
- 免費簽名 7 天續簽、最多 3 個自簽 App；付費開發者帳號（US$99/年）可免除。
- token 存 UserDefaults（自用版），非 Keychain。
- Apple 若調整 iOS 26 即時動態／小工具在 CarPlay 的規則，顯示方式可能失效。
