# DBX4ODBC Data Explorer IDE 獨立支線

安裝這個套件後，你的 Delphi IDE **Data Explorer** 視窗裡會多出一個與 **FireDAC** 並列的 **`DBX4ODBC`** 分支。
不用修補或依賴原本的 dbExpress Data Explorer 外掛，也不會影響你原本的 `dbx4odbc` 執行時期程式。

- IDE 套件清單顯示名稱：**`DBX4ODBC Data Explorer Integration by Eden Wu`**
- 目前支援的 IDE 位元數：Win32（Delphi IDE 本身是 32 位元程式）

> **定位說明**：本套件屬於**可選項**，適用於未來 `dbExpress` 不再出現於 Data Explorer 內（或希望將 `DBX4ODBC` 獨立成頂層支線）的情境；一般使用只需安裝 [`packages/DataExplorer`](../DataExplorer/README_TW.md) 即可。

---

## 安裝方式（二選一）

### 自動安裝（推薦）

目前相容 **Delphi 10 Seattle（`230`）～ 13 Florence（`370`）**。

1. 先關閉 Delphi IDE。
2. 在 PowerShell 執行：

```powershell
cd packages\DataExplorerIDE
.\Install.ps1
```

> 多版本可加 `-BdsPath 'D:\RADStudio\<版本號>'`（例如 `22.0`）；被 ExecutionPolicy 擋住可改跑：
> `powershell -ExecutionPolicy Bypass -File .\Install.ps1`
> 反安裝：`.\Install.ps1 -Uninstall`

---

### 手動安裝

1. 先建置或安裝驅動套件 [`packages/DataExplorer`](../DataExplorer/README_TW.md)，並確認 `C:\Users\Public\Documents\Embarcadero\Studio\<版本號>\Bpl\` 內已有對應的 `DbxOpenOdbcDataExplorer<後綴>.bpl`（若沒有，複製過去即可）。
2. 在 Delphi 打開 `DbxOpenOdbcExplorerIDE.dpk` → **Build** → **Install**。

> 例如 D11 為 `22.0` / `280`、D12 為 `23.0` / `290`、D13 為 `37.0` / `370`；反安裝在 `Component → Install Packages...` 按 **Remove** 即可。

---

## 裝好後可以做什麼

- **管理連線**
  - 在 **`DBX4ODBC`** 上按右鍵：**`Add New Connection...`**（新增連線）、**`Refresh`**（重新讀取）。
  - 在連線上按右鍵：**`Connect`**（連線）、**`Disconnect`**（斷線）、**`Edit Connection...`**（修改）、**`Delete Connection`**（刪除）、**`Refresh`**。
  - 連線設定會直接讀寫 IDE 原本的 `dbxconnections.ini`，只會顯示 `DbxOpenOdbc`、`OpenOdbc` 或 `DBX4ODBC.*` 的連線。
- **瀏覽資料表結構**
  - 展開連線後會看到 **`Tables`**、**`Views`**、**`Synonyms`**、**`Procedures`** 與欄位型別。
  - 已自動隱藏 `sys`、`INFORMATION_SCHEMA` 與系統表，畫面清爽好找。
  - 資料表會顯示成 `資料庫名稱.Schema.表名`（例如 `ADBDEMOS.dbo.employee`）。
- **直接看資料＆改資料**
  - 在資料表或檢視表上按右鍵 → **`View`**，會在 IDE 中間開出一個可編輯分頁。
  - 上方 SQL 輸入框按 **`Enter`** 就會重新查詢。
  - 每次抓取 **100 筆**（`PacketRecords = 100`），改完資料按底部 **`Apply Updates`** 寫回資料庫，想放棄修改按 **`Revert All`**。
- **拖到表單上用**
  - 直接把 **`DBX4ODBC`** 底下的連線拖到 Form 或 `TDataModule` 上，就會自動放好一個設定完畢的 **`TSQLConnection`**。

---

## 常見問題

- **打開 Data Explorer 沒看到 `DBX4ODBC`？**
  - 先確認 `Component → Install Packages...` 裡面有勾選 `DBX4ODBC Data Explorer Integration by Eden Wu`。
  - 如果剛裝完沒出現，重開一次 Delphi 即可（套件啟動時會自動等待 IDE 準備好再掛上去）。
- **按 `Connect` 或 `View` 說找不到 `DbxOpenOdbcDataExplorer280.bpl`？**
  - 確認 `DbxOpenOdbcDataExplorer280.bpl` 有跟 `DbxOpenOdbcExplorerIDE280.bpl` 放在同一個資料夾（用 `Install.ps1` 安裝會自動幫你放好）。

---

## 檔案說明

```text
packages/DataExplorerIDE/
├── Install.ps1                      # 一鍵編譯、複製並註冊到 IDE（支援 -Uninstall）
├── Build.ps1                        # 只編譯不安裝
├── DbxOpenOdbcExplorerIDE.dpk       # IDE 套件專案檔（D11: {$LIBSUFFIX '280'}）
├── DbxOpenOdbcExplorerPlugin.pas    # 樹狀節點、右鍵選單與拖放 TSQLConnection
├── DbxOpenOdbcExplorerMetadata.pas  # 讀取資料庫結構（自動過濾系統表）
├── DbxOpenOdbcConnDialog.pas        # 新增／編輯連線視窗
├── DbxOpenOdbcViewFrame.pas / .dfm  # IDE 內嵌可編輯資料分頁
├── .gitignore
└── README_TW.md
```
