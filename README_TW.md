# Open DBX4 ODBC Driver Remastered (dbx4odbc)

純原生 Delphi dbExpress (DBX4) ODBC 驅動程式 (支援 Win32 & Win64)

[English Documentation](README.md)

---

## 專案資訊

- **驅動名稱 (Driver Name)**：`DbxOpenOdbc`（或 `OpenOdbc`）
- **產品名稱**：Open DBX4 ODBC Driver Remastered
- **版本 (Version)**：`4.2612.2`
- **架構**：100% 純 Pascal 原生 DBX4 (`Data.DBXCommon`)
- **支援平台**：Windows 32 位元 (Win32) 與 64 位元 (Win64)
- **支援 Delphi 版本**：RAD Studio XE2 至 12 Athens、13+
- **原始專案與作者**：[Open DbExpress (SourceForge)](http://sourceforge.net/projects/open-dbexpress/) by Edward Benson, Vadim V. Lopushansky (2001-2012)
- **重構與現代化**：Eden Wu (2019-2026) — Native DBX4 純 Pascal 架構重構
- **授權協議**：GNU Lesser General Public License (LGPL) 2.1 or later
- **專案原始庫**：[https://github.com/Eden5Wu/dbx4odbc](https://github.com/Eden5Wu/dbx4odbc)

---

## 1. 初次使用工程師導讀 (Getting Started Guide)

**Open DBX4 ODBC Driver Remastered** 是一套專為現代 Delphi 設計的輕量、極速、純原生 dbExpress (DBX4) ODBC 驅動程式。

如果您正在開發、維護或現代化升級 Delphi 資料庫系統（例如 ERP、MES、POS、金融交易軟體），本驅動程式能為您提供**最無負擔、開箱即用**的連線體驗：

### 為什麼選擇 Open DBX4 ODBC Driver Remastered？
- **零外部 DLL 部署 (Zero-DLL Deployment)**：徹底擺脫舊版歷史包袱，不需要隨程式部署 `dbxoodbc.dll`、`dbxadapter30.dll` 或任何第三方 DLL。底層直接對接 Windows 作業系統內建的標準 ODBC 管理員 (`odbc32.dll`)。
- **免安裝 BPL 套件 (Zero-BPL Requirement)**：程式編譯與執行**完全不需要**在 IDE 安裝任何設計期套件 (`.bpl`)。只要將 4 個原始碼檔案放進專案，編譯後便是一體成型的原生二進位執行檔。
- **全方位多資料庫支援 (Universal Multi-DBMS)**：標準通用 ODBC 規格，無縫連線 Microsoft SQL Server、PostgreSQL、MySQL / MariaDB、SQLite、Oracle、Microsoft Access 等任意資料庫。
- **Win32 & Win64 雙平台原生支援**：一套共用程式碼，完美支援 32 位元與 64 位元編譯。
- **原生驅動連線池 (Native Connection Pooling)**：直接對接 Windows ODBC Driver Manager 原生連線池 (`Pooling=True`)，實現 5.6 倍連線回收加速 (ADR-003) 與單機 570+ QPS 吞吐，無狀態中間層隨開即用。
- **多陳述式 Batch SQL 游標自主防禦**：智慧略過多語句 SQL 中的非資料列輸出（如 `DECLARE`、`SET` 等變數宣告），徹底根絕 "Cursor not returned" 錯誤，無需人工補加 `SET NOCOUNT ON`。
- **無縫相容 ADO/OLE DB 連線字串**：若您正著手將舊版 ADO (`TADOConnection`) 程式遷移至 dbExpress，您可以直接傳入現有的 ADO 連線字串，驅動程式內建的智慧轉譯器會自動轉換，完全免改字串。
- **SQL Server 驅動自動偵測**會從客戶端已安裝的驅動中選擇。憑證驗證設定請見本頁 TLS 常見問題。

---

### 📊 2026 年度效能評測亮點 (Performance Benchmarks)
在針對 **FireDAC**、**ADO / dbGo**、**EMBT DBX SNC** 與 **EMBT DBX ODBC** 的實體基準測試中：
- **字串緩衝零拷貝直讀優化 (Direct String Buffer)**：大幅優化字串欄位讀取路徑，直接由堆疊緩衝區呼叫 `SetString` 寫入目標字串，徹底消除中間 `TBytes` 堆積配置與額外記憶體複製（在寬主檔巡覽中減少逾 140 萬次 heap allocation），帶來 **10.2% 驅動層讀取效能飛躍**（23,000+ 筆 x 76 欄耗時自 27.9 秒縮短至 25.0 秒），並通過 100% SHA-256 位元級全量資料一致性校驗。
- **DataSnap 實戰封裝**：**直接與 FireDAC 戰平**（141.7 ms vs 87.7 ms，兩者皆完全處於 200 ms 以內的瞬間反饋門檻）。
- **多 Memo 核心主檔**：**速度為 EMBT 原廠 SNC 的 26 倍**（155.7 ms vs 4,182.7 ms），徹底消除了 48,000 次網路封包來回的 4 秒嚴重卡頓。
- **實體記憶體佔用**：**全場最低**（15.9 MB ~ 29.1 MB 工作集）。
- **穩定性卓越**：不同於原廠 EMBT DBX ODBC 在超寬表（210 欄）與 BLOB 串流直接崩潰拋錯（`Invalid cursor position`），DBXOODBC 全程無損穩定運行。

👉 **閱讀完整評測報告與測試套件**：
- 📄 [完整評測報告 (繁體中文)](docs/benchmarks/delphi-data-access-benchmark-2026_TW.md)
- 📄 [Full Benchmark Report (English)](docs/benchmarks/delphi-data-access-benchmark-2026.md)
- 🛠️ [自動化評測專案原始碼](benchmarks/README.md) (`benchmarks/BenchDataEngines.dpr`)

### 🏛️ 架構決策紀錄 (Architecture Decision Records, ADR)
本專案秉持極致嚴謹的工程紀律，針對各項核心架構探索與效能評估建立正式 ADR 紀錄：
- 所有欄位都符合條件的有界結果集會使用區塊繫結。結果集含 LOB 或不符合繫結條件的欄位時，使用循序 `PreFetchRow`。 [ADR-001](docs/design/ADR-001-row-fetch-strategy_TW.md) · [English](docs/design/ADR-001-row-fetch-strategy.md)
- 📄 **[ADR-002: 欄位值轉移與專用 ByteReader 優化策略](docs/design/ADR-002-bytereader-strategy_TW.md)** ([English](docs/design/ADR-002-bytereader-strategy.md))：評估專用 ByteReader 與 `System.Move` 替代原生迴圈，在 33,398 行摘要資料與 319.5 MB 圖片比對中通過 100% 正確性驗證，但實測短字串微架構開銷與 ClientDataSet 傳輸瓶頸使收益未能重現，確立維持 Delphi 原生通用實作。
- 📄 **[ADR-003: 採用 Windows ODBC Driver Manager 原生連線池架構決策](docs/design/ADR-003-native-connection-pooling_TW.md)** ([English](docs/design/ADR-003-native-connection-pooling.md))：透過同基準實測對比自建應用層連線池與 Windows ODBC Driver Manager 原生連線池（`SQL_CP_ONE_PER_HENV` + `SQL_CP_STRICT_MATCH`），實現 5.6 倍連線加速（`3.221 ms` vs `17.967 ms`）、16 執行緒 572.3 QPS 高吞吐與零額外網路往返之 TDS `fResetConnection` 會話隔離，同時維持 4 個純 Pascal 單元的極簡架構。

---

### 📦 透過 Boss 安裝（選用）

使用 [Boss](https://github.com/HashLoad/boss) 可在既有 Delphi 專案中下載並管理整套原始碼：

```powershell
boss install github.com/Eden5Wu/dbx4odbc
```

Boss 會將 `source/` 中的四個原生 Runtime 單元加入專案搜尋路徑；應用程式編譯與執行不需要安裝 IDE BPL。自 `4.2611.9` 起專案改採 `4.yymm.sn` 三段式 SemVer 版號規則，使 `boss.json` 與 Driver 正式版號完全一致。

**選用：IDE Data Explorer。** Boss 也會下載 `packages/DataExplorer/`，但不會自動編譯或註冊 BPL。需要 Data Explorer 的使用者，請切換至 Boss 下載的套件根目錄並執行：

```cmd
packages\DataExplorer\Install.bat -Verify
```

亦可依 PowerShell 執行原則使用 `packages\DataExplorer\Install.ps1 -Verify`。現有安裝器會自動編譯對應 Delphi 版本的 Win32 BPL，並註冊 `dbxdrivers.ini`；詳見 [Data Explorer 安裝說明](packages/DataExplorer/README_TW.md)。IDE 連線還需有相應的 32 位元 ODBC Driver。安裝後應保留套件目錄及產生的 BPL；若 Boss 更新或移除套件，可能需要重新執行 IDE 安裝器。

---

## 可選用的正式 Factory 函式庫

Native DBX4 Driver 繼續保持 `source/` 四個核心單元。
正式應用程式可另外將 `lib/factory/` 加入 Delphi Search Path：
`TDBX4ODBCFactory` 提供通用 ODBC 資料庫操作介面；
`TDBXMSSQLFactory` 只封裝 SQL Server 專屬功能。
Class Helpers 獨立成單元，避免多個 DBMS Factory 重複宣告。
Boss 的必要來源目錄仍只有 `source/`，不強制引用 Factory。

- [Factory API、生命週期與移植說明（繁體中文）](lib/factory/README_TW.md) · [English](lib/factory/README.md)
- [跨 DBMS 使用範例](demos/factory/FactoryUsage.dpr)
- [離線 Factory 測試](tests/factory/FactorySmoke.dpr)

---

## 2. 快速上手（30 秒完成連線）

### 步驟 1：將原始碼加入專案
將 `source/` 目錄加入專案的 **Search Path**（或直接把以下 4 個原始碼檔案拉進專案）：
- `source/OdbcApi.pas`
- `source/DbxOpenOdbcDialects.pas`
- `source/DbxOpenOdbcCore.pas`
- `source/DbxOpenOdbcDriver.pas`

### 步驟 2：引用驅動單元
在您的 Form 或 DataModule 程式碼中加入 `DbxOpenOdbcDriver`：

```delphi
uses
  Data.DB, Data.SqlExpr, DbxOpenOdbcDriver;
```

### 步驟 3：建立 TSQLConnection 並開啟連線

```delphi
procedure TForm1.ConnectDatabase;
var
  SQLConn: TSQLConnection;
  Query: TSQLQuery;
begin
  SQLConn := TSQLConnection.Create(nil);
  try
    SQLConn.DriverName := 'DbxOpenOdbc';
    SQLConn.GetDriverFunc := 'getSQLDriverODBCW';
    SQLConn.LibraryName := 'DbxOpenOdbcDriver';
    SQLConn.VendorLib := 'ODBC32.DLL';
    SQLConn.LoginPrompt := False;

    // 寫法 A：Microsoft SQL Server（支援具名執行個體如 .\SQLEXPRESS 與 Shared Memory）
    SQLConn.Params.Values['ConnectionString'] :=
      'Driver={ODBC Driver 17 for SQL Server};Server=127.0.0.1;Database=DBDEMOS;Uid=sa;Pwd=secret;';

    // 寫法 B：PostgreSQL
    // SQLConn.Params.Values['ConnectionString'] :=
    //   'Driver={PostgreSQL Unicode};Server=localhost;Port=5432;Database=mydb;Uid=postgres;Pwd=secret;';

    // 寫法 C：MySQL / MariaDB
    // SQLConn.Params.Values['ConnectionString'] :=
    //   'Driver={MySQL ODBC 8.0 Unicode Driver};Server=localhost;Port=3306;Database=mydb;Uid=root;Pwd=secret;';

    // 寫法 D：SQLite
    // SQLConn.Params.Values['ConnectionString'] :=
    //   'Driver={SQLite3 ODBC Driver};Database=C:\Data\app.db;';

    // 寫法 E：直接傳入現有 ADO / OLE DB 連線字串（智慧自動轉譯！）
    // SQLConn.Params.Values['Database'] :=
    //   'Provider=SQLOLEDB;Data Source=127.0.0.1;Initial Catalog=ADBDEMOS;User ID=sa;Password=secret;';

    SQLConn.Open;

    // 使用標準 TSQLQuery 執行查詢
    Query := TSQLQuery.Create(nil);
    try
      Query.SQLConnection := SQLConn;
      Query.SQL.Text := 'SELECT TOP 10 CustNo, Company FROM Customer';
      Query.Open;
      while not Query.Eof do
      begin
        Writeln(Query.FieldByName('Company').AsString);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
  finally
    SQLConn.Free;
  end;
end;
```

---

## 3. 連線字串與智慧轉譯引擎 (Connection Strings & Smart Translation)

### 3.1 參數讀取入口（依優先順序）
驅動程式會依序自 `TSQLConnection.Params` 讀取連線字串：
1. `SQLConnection.Params.Values['ConnectionString']` *(最推薦的現代標準入口)*
2. `SQLConnection.Params.Values['Database']` *(標準 DBX 相容屬性；亦可直接塞入整串連線字串)*
3. `SQLConnection.Params.Values['Custom String']` *(舊版 3.x 歷史相容屬性)*

> **相容性提醒**：若 `Database` 或 `Custom String` 含有完整連線字串（如開頭為 `Provider=` 或 `Driver=`），驅動會自動優先採納，避免空範本覆蓋設定。

### 3.2 ADO / OLE DB 參數自動映射表
直接傳入 ADO 連線字串時，智慧轉譯引擎會自動對應至原生 ODBC 參數：

| ADO / OLE DB 參數名稱 | 自動轉譯後之原生 ODBC 參數 | 說明與用途 |
| :--- | :--- | :--- |
| `Provider=SQLOLEDB / MSOLEDBSQL / SQLNCLI...` | `Driver={系統安裝之最佳 SQL 驅動}` | 自動由新到舊匹配最佳現代驅動 |
| `Data Source=...` / `Address=...` | `Server=...` | 伺服器主機名或 IP 與 Port |
| `Initial Catalog=...` | `Database=...` | 資料庫名稱 |
| `User ID=...` | `Uid=...` | 登入帳號 |
| `Password=...` | `Pwd=...` | 登入密碼 |
| `Integrated Security=SSPI` | `Trusted_Connection=yes` | Windows 整合身分驗證 |
| `Application Name=...` / `Application_Name=...` | `APP=...` | 於 SQL Server Profiler 之 `ApplicationName` 即時顯示 |
| `Workstation ID=...` | `WSID=...` | 於 SQL Server Profiler 之 `HostName` 顯示機台名稱 |

### 3.3 主流資料庫連線字串速查 (DBMS Quick Reference)
本驅動程式為通用標準 ODBC 規範，可連線至任何支援 ODBC 的關聯式資料庫。專案於 `demos/connections/` 內提供各主流資料庫的連線範例單元：

| 資料庫系統 (DBMS) | 建議 ODBC 驅動程式 | 連線字串 (ConnectionString) 範例 | 範例單元 |
| :--- | :--- | :--- | :--- |
| **Microsoft SQL Server** | ODBC Driver 18/17 for SQL Server | `Driver={ODBC Driver 17 for SQL Server};Server=127.0.0.1;Database=mydb;Uid=sa;Pwd=secret;` | [`dbx_mssql_connect.pas`](demos/connections/dbx_mssql_connect.pas) |
| **PostgreSQL** | PostgreSQL Unicode / ANSI | `Driver={PostgreSQL Unicode};Server=localhost;Port=5432;Database=mydb;Uid=postgres;Pwd=secret;` | [`dbx_postgresql_connect.pas`](demos/connections/dbx_postgresql_connect.pas) |
| **MySQL / MariaDB** | MySQL ODBC 8.0/9.0 Unicode Driver | `Driver={MySQL ODBC 8.0 Unicode Driver};Server=localhost;Port=3306;Database=mydb;Uid=root;Pwd=secret;` | [`dbx_mysql_connect.pas`](demos/connections/dbx_mysql_connect.pas) |
| **Firebird** | Firebird/InterBase(r) driver | `Driver={Firebird/InterBase(r) driver};Dbname=localhost:C:\Data\mydb.fdb;Uid=SYSDBA;Pwd=masterkey;CharacterSet=UTF8;Dialect=3;` | [`dbx_firebird_connect.pas`](demos/connections/dbx_firebird_connect.pas) |
| **SQLite** | SQLite3 ODBC Driver | `Driver={SQLite3 ODBC Driver};Database=C:\Data\app.db;` | [`dbx_sqlite_connect.pas`](demos/connections/dbx_sqlite_connect.pas) |
| **Oracle Database** | Oracle in OraClient / Instant Client | `Driver={Oracle in OraClient19Home1};Dbq=ORCL;Uid=scott;Pwd=tiger;` | [`dbx_ora_connect.pas`](demos/connections/dbx_ora_connect.pas) |
| **Microsoft Access** | Microsoft Access Driver (*.mdb, *.accdb) | `Driver={Microsoft Access Driver (*.mdb, *.accdb)};Dbq=C:\Data\mydb.accdb;` | [`dbx_access_connect.pas`](demos/connections/dbx_access_connect.pas) |
| **Borland / Corel Paradox** | Microsoft Paradox Driver (*.db ) (Win32) | `Driver={Microsoft Paradox Driver (*.db )};Dbq=C:\Data\Legacy;DefaultDir=C:\Data\Legacy;DriverID=538;Fil=Paradox 5.X;` | [`dbx_paradox_connect.pas`](demos/connections/dbx_paradox_connect.pas) |
| **SAP Sybase ASE** | Adaptive Server Enterprise | `Driver={Adaptive Server Enterprise};Server=127.0.0.1;Port=5000;Database=mydb;Uid=sa;Pwd=secret;` | [`dbx_sybase_connect.pas`](demos/connections/dbx_sybase_connect.pas) |

---

## 4. 擴充功能與連線參數 (Extended Features & Options)

擴充參數可透過 **`SQLConnection.Params` 獨立設定**，亦可直接**包在連線字串中**。

### 4.1 `TrimFixedChar`（自動修剪定長字串尾隨空白）
- **功能描述**：自動移除定長字元欄位（`CHAR`、`NCHAR`、`ftFixedChar`）結尾的補滿空白。
- **預設值**：`True`（預設開啟）
- **解決的痛點**：SQL Server 對於 `CHAR(10)` 未滿長度時會強制補空白（例如存入 `'ABC'` 實際為 `'ABC       '`）。若未修剪，Delphi 字串比對 `Field.AsString = 'ABC'` 會失敗判定為不相等。開啟此選項後自動消除尾隨空白，免去全專案手動寫 `Trim()` 的痛苦。
- **相容別名**：`Trim Char`、`TrimChar`、`Trim Fixed Char`
- **設定範例**：
  ```delphi
  SQLConnection1.Params.Values['TrimFixedChar'] := 'True'; // 或設為 'False' 保留原樣空白
  ```

### 4.2 `TrimVarChar`（修剪變長字串尾隨空白）
- **功能描述**：選用功能，移除可變長度字元欄位（`VARCHAR`、`NVARCHAR`）結尾的空白。
- **預設值**：`False`（預設關閉）
- **使用建議**：變長字串本身不會被資料庫自動補空白，只有在使用者特意輸入或舊資料轉檔時才會有尾端空白。為避免破壞特定排版格式，預設關閉；若資料庫存在髒資料需強制過濾時可設為 `True`。
- **相容別名**：`Trim Var Char`
- **設定範例**：
  ```delphi
  SQLConnection1.Params.Values['TrimVarChar'] := 'True';
  ```

### 4.3 `UseUnicode`
- **功能描述**：啟用或停用字元與大文字欄位（`NCHAR`、`NVARCHAR`、`NTEXT`、`TEXT`、`VARCHAR(MAX)`）的 Unicode 欄位映射。
- **預設值**：`True`
- **設定選項**：
  - `UseUnicode=True`（預設）：
    - `nchar` / `nvarchar` 映射為 `ftWideString` (`TWideStringField`)。
    - `text` / `varchar(max)` / `ntext` / `nvarchar(max)` 映射為 `ftWideMemo` (`TWideMemoField`)，使用 `SQL_C_WCHAR` 寬字元串流讀取，徹底杜絕 DataSnap / Midas 封包解析失敗（0x2702 錯誤）。
  - `UseUnicode=False`：
    - `nchar` 映射為 `ftFixedChar` (`TStringField`)。
    - `nvarchar` 映射為 `ftString` (`TStringField`)。
    - `text` / `varchar(max)` / `ntext` / `nvarchar(max)` 映射為 `ftMemo` (`TMemoField`)。
    - 避免既有 `.dfm` 靜態宣告的 `TStringField` 或 `TMemoField` 欄位發生 `Type mismatch: expecting String actual WideString` 錯誤。

- **設定範例**：
  ```delphi
  SQLConnection1.Params.Values['UseUnicode'] := 'True';  // 或 'False'
  ```

### 4.4 `MARS_Connection`（多重作用中結果集）
- **功能描述**：啟用 SQL Server 多重結果集並行查詢技術。
- **預設值**：自動為 SQL Server 連線啟用 (`MARS_Connection=yes`)
- **解決的痛點**：標準 ODBC 在單一連線上若有尚未 Fetch 完的 Query，會鎖死連線並拋出 `[HY000] Connection is busy with results for another command`。啟用 MARS 後，單一連線可同時開啟多個 Dataset 自由操作。

> [!IMPORTANT]
> **驅動程式 MARS 支援性關鍵提醒**：
> - **舊版驅動不支援 MARS**：Windows 系統內建的 1999 年舊版驅動 `sqlsrv32.dll`（即 `Driver={SQL Server}`）以及舊版 `SQLOLEDB`（Microsoft OLE DB Provider for SQL Server）**完全不支援 MARS**。若強制使用 `sqlsrv32.dll` 或 `SQLOLEDB`，在同時執行多個查詢或有未讀取完的 Dataset 時，仍會觸發 `[HY000] Connection is busy with results for another hstmt` 鎖定錯誤。
> - **支援 MARS 的現代驅動**：微軟自 SQL Server 2005 引入 MARS 技術，僅下列現代驅動原生支援：
>   - `ODBC Driver 11 / 13 / 17 / 18 / 19+ for SQL Server`（強烈建議使用）
>   - `SQL Server Native Client 10.0 / 11.0`（`sqlncli10.dll` / `sqlncli11.dll`）
> - `DbxOpenOdbc` 的動態驅動解析機制會自動優先媒合本機安裝的最高版本現代驅動，以確保 MARS 功能無縫運作。

> [!TIP]
> **舊版驅動環境之架構因應建議（無 MARS 支援時）**：
> 
> 若因客戶端環境限制必須使用不支援 MARS 的舊版驅動（如 `sqlsrv32.dll` 或 `SQLOLEDB`），建議採用以下 Delphi 離線資料集架構：
> 1. **改用 `TClientDataSet` (CDS)**：透過 `TDataSetProvider` 將查詢結果完整載入至記憶體（建議將 `PacketRecords` 設為 `-1`），後續的資料巡覽、排序（IndexFieldNames）、過濾（Filter）與 Lookup 均在本地記憶體中完成。
> 2. **確保底層游標即時關閉**：資料載入 CDS 後，底層的資料庫游標即刻釋放，能徹底避免因游標重疊而引發的 `[HY000] Connection is busy with results for another hstmt` 鎖定錯誤。
> 3. **獨立連線方案**：若查詢資料量極大不適合全數載入記憶體，且需交錯執行操作，則應配置另一條獨立的 `TSQLConnection` 實例。

### 4.5 SQL Server Profiler 即時監控追蹤
- **`APP` / `Application Name`**：在 SQL Server Profiler（`ApplicationName` 欄位）及 `sys.dm_exec_sessions` 即時顯示您的系統名稱。
- **`WSID` / `Workstation ID`**：在 SQL Server Profiler（`HostName` 欄位）顯示用戶端的電腦名稱。
- **設定範例**：
  ```delphi
  SQLConnection1.Params.Values['ConnectionString'] := 
    'Driver={ODBC Driver 17 for SQL Server};Server=...;Database=...;APP=ERP_人資系統;WSID=PC_HR01;';
  ```


### 4.6 `SchemaOverride`（預設結構描述覆寫與中繼資料加速）
- **功能描述**：定義結構描述（Schema）的萬用對應規則，在查詢未帶 Schema 前綴的資料表時，自動指定預設 Schema（如 `dbo`）。
- **預設值**：無（隨附之 MSSQL 連線設定檔已預設配置為 `%.dbo`）。
- **設定語法**：`[CatalogPattern.]ReplacementSchema`
  - `SchemaOverride=%.dbo`：比對任意 Catalog（`%`），並將中繼資料解析導向 `dbo` Schema。
- **工程師必知核心效益**：
  - **確保正確抓取主鍵與索引（`pfInKey`）**：當 `TSQLQuery.GetMetadata = True` 或 `TSQLDataSet` 查詢表格架構時，dbExpress 會執行 `GetIndexColumns`。若未設定 `SchemaOverride`，驅動程式或 IDE 設計期可能會全庫跨 Schema 搜尋或比對失敗，導致 `IndexDefs` 為空、欄位無法取得 **`pfInKey`**。
  - **大幅加速中繼資料查詢**：明確限縮在指定 Schema（如 `dbo`），避免大型資料庫在跨多個 Schema 時反覆掃描系統型錄造成的延遲。
  - **確保 DataSnap / Provider 正確回寫**：避免 `TDataSetProvider.ApplyUpdates` 因同名表格跨 Schema 造成 SQL 解析歧義。
- **設定範例**：
  - 在 Delphi 程式碼中：
    ```delphi
    SQLConnection1.Params.Values['SchemaOverride'] := '%.dbo';
    ```
  - 在 `dbxdrivers.ini` / `dbxconnections.ini` 設定檔中：
    ```ini
    [MSSQL_Native_ODBC]
    SchemaOverride=%.dbo
    ```

#### 主流資料庫 `SchemaOverride` 支援與適用性一覽表

| 資料庫系統 | 支援度 | 典型設定範例 | 說明 |
| :--- | :---: | :--- | :--- |
| **Microsoft SQL Server** | **必須 / 強烈推薦** | `SchemaOverride=%.dbo` | 確保預設 `dbo` 與自訂結構描述正確解析，使主鍵 `pfInKey` 正常取得。 |
| **Oracle** | **支援 / 推薦** | `SchemaOverride=%.LOGIN_ID` | 當登入帳號與資料表擁有者不同時必用（**名稱須大寫**）。 |
| **PostgreSQL** | **支援 / 推薦** | `SchemaOverride=%.public` | 支援多 Schema 架構，預設覆寫為 `public`。 |
| **MySQL / MariaDB** | **不適用 (禁用)** | *(留空，不設定)* | 僅具備 Database (Catalog) 概念而無獨立 Schema 分層，設定反而會導致查詢失效。 |
| **SQLite / MS Access** | **不適用 (無此概念)** | *(留空，不設定)* | 單一檔案結構，不具備 Schema 分層。 |

### 4.7 `Pooling`（Windows ODBC Driver Manager 原生連線池）
- **功能描述**：啟用由微軟 Windows ODBC Driver Manager (`odbc32.dll`) 原生管理的驅動層連線池，底層透過獨立隔離的環境控制代碼（`SQL_CP_ONE_PER_HENV` + `SQL_CP_STRICT_MATCH`）運作。
- **預設值**：`False`（預設關閉，確保 100% 向後相容）
- **核心優勢**：
  - **無狀態短連線提速 5.6 倍**：在 DataSnap、SOAP、WebService 等短連線架構下，將 SQL Server 單次「連線 -> 查詢 -> 斷線」延遲從 `17.967 ms` 降至 **`3.221 ms`**（8 執行緒達 `305.5 QPS`，16 執行緒達 `572.3 QPS`）。
  - **SQL Server 零額外網路往返會話重置**：直接利用 TDS 7.1+ 協定層之 `fResetConnection` 旗標（夾帶於下次借出後的第一個 SQL 封包標頭），零額外網路往返即可自動清空 `#temp` 暫存表、`CONTEXT_INFO` 並還原預設交易隔離層級。
  - **未提交交易自動回滾**：連線關閉歸還前自動回滾未提交之 DBX 交易。
  - **進程級 `SQLHENV` 嚴格隔離**：同進程內其他第三方 ODBC 元件（無論在 `dbx4odbc` 初始化前或後建立）皆完全不受影響。
- **設定範例**：
  ```delphi
  // 方式 A：於 TSQLConnection.Params 設定
  SQLConnection1.Params.Values['Pooling'] := 'True'; // 或 'False' 停用

  // 方式 B：直接寫入 ConnectionString 內
  SQLConnection1.Params.Values['ConnectionString'] :=
    'Driver={ODBC Driver 17 for SQL Server};Server=127.0.0.1;Database=ERP_DB;Uid=sa;Pwd=secret;Pooling=True;';
  ```

> [!WARNING]
> **dbx4odbc 不支援 Delphi 原生 DBXPool。** 請勿設定 `DelegateConnection=DBXPool`。需要池化時，請設 `Pooling=True`，並在 Windows ODBC 資料來源管理員設定已安裝的驅動。

> [!NOTE]
> **多資料庫池化驗證狀態與 `CPTimeout` 條件**：
> 1. **系統登錄檔 `CPTimeout`**：Windows `odbc32.dll` 僅針對在系統登錄檔 `HKLM\SOFTWARE\ODBC\ODBCINST.INI\<DriverName>`（32 位元為 `WOW6432Node`）中設有 `CPTimeout > 0` 的驅動程式啟用連線池（微軟官方 SQL Server 驅動預設為 `CPTimeout=60`）。第三方驅動請確認已設定 `CPTimeout`，否則 `odbc32.dll` 會安全退回一般無池化連線。
> 2. **各資料庫驅動之會話狀態重置 (Session Reset) 實測差異**：
>    - **SQL Server (`msodbcsql17.dll`) 與 MariaDB/MySQL (`myodbc8w.dll` 8.0+) — 完整自動重置 (PASS)**：於連線池複用時分別透過協定層 `fResetConnection` 與 `COM_RESET_CONNECTION` 自動回滾未提交交易、刪除暫存表、清空會話變數並還原預設隔離層級。
>    - **PostgreSQL 和 Firebird** 可以重用連線，也能回滾未提交的 DBX 交易。下一次借到同一條連線時，上一個使用者建立的暫存表或改過的設定可能還在。關閉連線前，請刪除用完的暫存表、恢復改過的設定，並結束用 SQL 開啟的交易。

---

我們在 PostgreSQL 建立一張暫存表後關閉連線。重新借到同一條連線時，暫存表還在。

## 5. 通用資料型別映射規範 (Data Type Mapping Reference)

本驅動程式遵循標準 ODBC SQL 資料型別（`SQL_CHAR`, `SQL_VARCHAR`, `SQL_WVARCHAR`, `SQL_INTEGER`, `SQL_TYPE_TIMESTAMP` 等）進行通用映射。以下以型別豐富的 Microsoft SQL Server 作為具體型別對照參照表（其他資料庫之對應型別如 PostgreSQL `VARCHAR`/`BYTEA`、MySQL `DATETIME`/`BLOB`、SQLite `TEXT`/`INTEGER` 均自動對應至相同標準 DBX4 欄位型別）：



| SQL Server 類型 | Delphi 欄位型態 (`TFieldType`) | VCL 欄位類別 (`TField`) | 說明與備註 |
| :--- | :--- | :--- | :--- |
| **int** | `ftInteger` | `TIntegerField` | 32 位元整數 |
| **bigint** | `ftLargeint` | `TLargeIntField` | 原生 64 位元長整數 |
| **smallint** | `ftInteger` | `TIntegerField` | 提升至 32 位元整數 |
| **tinyint** | `ftSmallint` | `TSmallIntField` | 16 位元短整數 |
| **bit** | `ftBoolean` | `TBooleanField` | 布林值 |
| **decimal / numeric** | `ftFMTBcd` | `TFMTBCDField` | 高精度 BCD 浮點數，無截斷風險 |
| **money / smallmoney** | `ftFMTBcd` | `TFMTBCDField` | 貨幣精確度 BCD |
| **float** | `ftFloat` | `TFloatField` | 64 位元雙倍精度浮點數 |
| **real** | `ftSingle` | `TSingleField` | 32 位元單倍精度浮點數 |
| **datetime / smalldatetime** | `ftTimeStamp` | `TSQLTimeStampField` | 完整毫秒時間戳記 |
| **date** | `ftDate` | `TDateField` | 純日期 |
| **time** | `ftTime` | `TTimeField` | 純時間 |
| **datetimeoffset** | `ftTimeStampOffset` | `TSQLTimeStampOffsetField` | 帶時區位移之時間戳記 |
| **char** | `ftString` | `TStringField` | `FixedChar=True`；啟動 `TrimFixedChar` 時自動除空白 |
| **varchar** | `ftString` | `TStringField` | 標準變長字串（長度 <= 8000） |
| **varchar(max)** | `ftWideMemo` / `ftMemo` | `TWideMemoField` / `TMemoField` | 受 `UseUnicode` 控制（`True` 為 `ftWideMemo`，`False` 為 `ftMemo`） |
| **text** | `ftWideMemo` / `ftMemo` | `TWideMemoField` / `TMemoField` | 傳統文字串流；受 `UseUnicode` 控制（`True` 為 `ftWideMemo`，`False` 為 `ftMemo`） |
| **nchar** | `ftWideString` / `ftString` | `TWideStringField` / `TStringField` | 受 `UseUnicode` 參數控制 |
| **nvarchar** | `ftWideString` / `ftString` | `TWideStringField` / `TStringField` | 受 `UseUnicode` 參數控制 |
| **ntext** | `ftWideMemo` / `ftMemo` | `TWideMemoField` / `TMemoField` | 受 `UseUnicode` 參數控制 |
| **nvarchar(max)** | `ftWideMemo` / `ftMemo` | `TWideMemoField` / `TMemoField` | 串流式 Unicode 大文字；受 `UseUnicode` 控制 |
| **binary** | `ftBytes` | `TBytesField` | 定長二進位資料 |
| **varbinary** | `ftVarBytes` | `TVarBytesField` | 變長二進位資料（長度 <= 8000） |
| **varbinary(max) / image** | `ftBlob` | `TBlobField` | 二進位大型物件串流 (BLOB) |
| **timestamp / rowversion** | `ftBytes` | `TBytesField` (Size = 8) | 8 位元組版本控制旗標 |
| **uniqueidentifier** | `ftString` | `TStringField` (Size = 38) | GUID 字串表現形式 |
| **sql_variant** | `ftString` | `TStringField` | 泛用型別字串 |

---

## 6. 進階開發技巧

### 6.1 底層 TDBXCommand 參數化查詢
若需要最高執行效能，可直接使用原生 `TDBXCommand` 搭配標準問號 `?` 佔位符：

```delphi
var
  Cmd: TDBXCommand;
  Reader: TDBXReader;
begin
  Cmd := SQLConn.DBXConnection.CreateCommand;
  try
    Cmd.CommandType := TDBXCommandTypes.DbxSQL;
    Cmd.Text := 'SELECT CustNo, Company FROM Customer WHERE Country = ? AND City = ?';

    // 呼叫 Prepare 自動偵測參數元數據
    Cmd.Prepare;
    Cmd.Parameters[0].Value.AsString := 'TW';
    Cmd.Parameters[1].Value.AsString := 'Taipei';

    Reader := Cmd.ExecuteQuery;
    try
      while Reader.Next do
        Writeln(Format('%s: %s', [Reader.Values[0].AsString, Reader.Values[1].AsString]));
    finally
      Reader.Free;
    end;
  finally
    Cmd.Free;
  end;
end;
```

### 6.2 多重結果集 (MRS) 批次讀取
執行批次 SQL 或預存程序一次回傳多個資料集：

```delphi
var
  Cmd: TDBXCommand;
  Reader: TDBXReader;
  SetIndex: Integer;
begin
  Cmd := SQLConn.DBXConnection.CreateCommand;
  try
    Cmd.Text := 'SELECT 1 AS n; SELECT 2 AS n; SELECT 3 AS n;';
    Reader := Cmd.ExecuteQuery;
    SetIndex := 1;

    while Reader <> nil do
    begin
      try
        while Reader.Next do
          Writeln(Format('第 %d 個結果集: value = %s', [SetIndex, Reader.Values[0].AsString]));
      finally
        Reader.Free;
      end;
      Reader := Cmd.GetNextReader; // 前進至下一個結果集
      Inc(SetIndex);
    end;
  finally
    Cmd.Free;
  end;
end;
```

### 6.3 交易管理與最佳實踐 (Transaction Management)

#### 1. 單一扁平交易架構 (不支援巢狀交易)
- **架構原則**：本驅動宣告 SupportsNestedTransactions := False。一條實體連線在同一時間**僅允許一個有效交易**。在交易未結束前重複呼叫 BeginTransaction 會被 VCL 直接攔截並拋出 sActiveTrans（交易已在使用中）。
- **底層原因**：ODBC 標準 API SQLEndTran(SQL_HANDLE_DBC, ...) 是以「連線代碼」為單位執行 Commit 或 Rollback，沒有交易序號或分層提交機制。
- **SQL Server 限制**：在 SQL Server 中重複下達 BEGIN TRAN 只會遞增 @@TRANCOUNT 計數器；內層 Commit 僅扣減計數、並未真正落盤，但只要內層呼叫一次 Rollback，**整個外層交易所有變更將被一併撤銷**。真正的分層隔離必須依賴 SAVE TRANSACTION（儲存點），而標準 ODBC API 並無儲存點的統一抽象層。
- **實務建議**：若有多個業務函數需共同納入交易，請在**最外層呼叫者統一管理**，或在啟動前以 if not SQLConnection.InTransaction then 進行防禦。

#### 2. Commit / Rollback 前務必關閉未讀完之查詢游標
- **AutoCommit 恢復機制**：呼叫 BeginTransaction 時連線切換為手動提交（SQL_AUTOCOMMIT_OFF），呼叫 Commit 或 Rollback 結束交易後，驅動程式會嘗試恢復為自動提交（SQL_AUTOCOMMIT_ON）。
- **游標卡住風險**：若連線上尚有 TSQLQuery 或 TDBXReader 未讀完全部資料列（保持 Active Cursor），SQL Server 會拒絕切回 AutoCommit（回傳 SQLSTATE 25000 Invalid transaction state）。
- **最佳實踐**：在執行 SQLConnection.CommitFreeAndNil 之前，務必確保所有查詢資料皆已讀取完畢或顯式呼叫 Query.Close。

#### 3. MARS (MARS_Connection=yes) 注意事項
- **並行查詢共用交易**：MARS 允許同一連線交錯執行多個查詢，但在交易區塊內，所有活躍語句共用同一個交易空間與鎖定資源。
- **Rollback 強制作廢**：在 MARS 連線上執行 Rollback 時，SQL Server 會依規範強制作廢該交易內所有尚未讀取完畢的結果集，後續對該 Reader 呼叫 .Next 將會收到游標失效警告。

---

### 6.4 原生 ODBC Array DML

`ExecuteOdbcArray` 是選用入口，目前支援 SQL Server ODBC Driver 17（已驗證 Win32 與 Win64）。它以同一條 DBX 連線執行一條帶位置參數的 `INSERT`、`UPDATE` 或 `DELETE`。每個 `?` 對應一個型別化陣列，各陣列長度須相同。支援 `Int32`、`BigInt`、`Unicode`、`Decimal`，各欄可傳入布林陣列標記 NULL。

```delphi
uses
  System.SysUtils, Data.DBXCommon, DbxOpenOdbcCore, DbxOpenOdbcDriver;

procedure UpdatePrices(Conn: TDBXConnection);
var
  Cmd: TDBXCommand;
  Tx: TDBXTransaction;
  Batch: TOdbcArrayResult;
begin
  Cmd := Conn.CreateCommand;
  try
    Cmd.CommandType := TDBXCommandTypes.DbxSQL;
    Cmd.Text := 'UPDATE dbo.Product SET PriceCents = ? WHERE Id = ?';
    Tx := Conn.BeginTransaction(TDBXIsolations.ReadCommitted);
    try
      Batch := ExecuteOdbcArray(Cmd, [
        TOdbcArrayParameter.Int32([2990, 4500]),
        TOdbcArrayParameter.Int32([101, 102])
      ]);
      if not Batch.Succeeded or (Batch.RowsAffected <> 2) then
        raise Exception.Create('批次更新未完成');
      Conn.CommitFreeAndNil(Tx);
    finally
      if Tx <> nil then
        Conn.RollbackFreeAndNil(Tx);
    end;
  finally
    Cmd.Free;
  end;
end;
```

一次執行可能部分成功。提交前檢查 `Succeeded`，失敗時可從 `Statuses` 和 `Diagnostics` 找出對應的參數組。診斷的 `RowIndex` 從 0 起算，`-1` 表示驅動沒有提供索引。`RowsAffected` 可能是 0 或大於處理組數，無法取得時為 `-1`。若呼叫端已有交易，批次會直接參與該交易，由原交易範圍負責提交或回滾。既有 `TDBXCommandHelper` 可以獨立使用。 [完整測試](tests/factory/ArrayDmlSmoke.dpr)

#### 透過 `TSQLQuery` 或 `TSQLDataSet` 執行

將 `lib/sqlexpr/` 加入搜尋路徑，並在 `uses` 引用 `DbxOpenOdbcSqlExpr` 和 `DbxOpenOdbcCore`。多載會使用元件已開啟的 `TSQLConnection` 和目前的交易。使用 `TSQLDataSet` 時，請將 `CommandType` 設為 `ctQuery`，並把 SQL 放入 `CommandText`。

```delphi
Query.SQL.Text := 'UPDATE dbo.Product SET PriceCents = :Price WHERE Id = :Id';
Batch := ExecuteOdbcArray(Query, [
  TOdbcArrayParameter.Int32([2990, 4500]),
  TOdbcArrayParameter.Int32([101, 102])
]);
```

`ParamCheck=True` 時，沿用 Delphi 的具名參數解析。按 SQL 中每個參數出現的順序傳入陣列，即使同名參數重複出現，每次都要傳入對應的陣列。`ParamCheck=False` 時，請直接使用帶 `?` 的 SQL。提交前請檢查批次回傳結果。[元件整合測試](tests/array_dml/SqlExprArrayDmlSmoke.dpr)

## 7. 常見問題與疑難排解 (FAQ)

#### Q1：為什麼查詢出來的 `CHAR` 欄位帶有許多尾隨空白？
- **解答**：本驅動預設已開啟 `TrimFixedChar=True`。若連線字串不小心覆蓋成 `TrimFixedChar=False`，定長空白會被保留。請確認設定 `SQLConn.Params.Values['TrimFixedChar'] := 'True';`。

#### Q2：既有舊系統畫面報錯 `Type mismatch: expecting String actual WideString`！
- **解答**：這是因為您的 `.dfm` 檔案建立了靜態 `TStringField` 欄位定義。只要在連線參數加入 `SQLConn.Params.Values['UseUnicode'] := 'False';`，驅動便會將 `nchar`/`nvarchar` 映射為 `TStringField`，`text`/`varchar(max)`/`ntext` 映射為 `TMemoField`。

#### Q3：連線至 `ODBC Driver 18 for SQL Server` 時出現 SSL 憑證驗證失敗？
ODBC Driver 18 預設啟用加密。在 SQL Server 相容性路徑上，若省略該選項，dbx4odbc 會補上 `TrustServerCertificate=yes`，使一般加密連線略過伺服器憑證驗證。正式環境請部署可信任的伺服器憑證，並明確設定 `Encrypt=yes;TrustServerCertificate=no;`。 [Microsoft ODBC 連線設定](https://learn.microsoft.com/en-us/sql/connect/odbc/dsn-connection-string-attribute#encrypt)

#### Q5：Adaptive Hybrid Fetch 何時使用區塊繫結？

結果集的所有欄位都必須符合繫結條件。只要查詢選入 LOB 欄位，即使欄值都是 NULL，整個結果集仍採循序 `SQLGetData`。 [ADR-001](docs/design/ADR-001-row-fetch-strategy_TW.md)

#### Q4：我需要安裝或部署任何 BPL 套件嗎？
- **解答**：**完全不需要。** 在專案中直接引用 `source/` 的 4 個檔案即可完成 100% 執行期連線。目錄下的 `packages/DataExplorer/` 僅供希望在 IDE 視窗的 Data Explorer 直接檢視資料表結構的開發者選用。

---

## 8. 目錄結構一覽 (Directory Layout)

```text
dbx4odbc/
├── source/                       # DBX4 ODBC 驅動程式
│   ├── DbxOpenOdbcDriver.pas     # 驅動註冊與 DBX 介面
│   ├── DbxOpenOdbcCore.pas       # ODBC 連線、指令與資料列讀取
│   ├── DbxOpenOdbcDialects.pas   # 各資料庫的相容性處理
│   └── OdbcApi.pas               # Windows ODBC API 介面
├── lib/
│   └── factory/                  # 選用的通用 ODBC 與 SQL Server Factory 函式庫
├── packages/                     # 選用的 Delphi IDE 整合
│   ├── DataExplorer/             # Data Explorer 套件與安裝工具
│   ├── DataExplorerD12Test/      # Delphi 12 套件載入測試
│   └── DataExplorerProviderTest/ # Data Explorer Provider 測試
├── demos/
│   ├── connections/              # 各資料庫的連線範例
│   ├── dbms/                     # 依資料庫分類的示範專案
│   └── factory/                  # Factory 函式庫使用範例
├── tests/
│   ├── factory/                  # Factory 基本功能測試
│   ├── metadata_test/            # 資料庫中繼資料測試
│   ├── mvp_test/                 # DBX4 API 與資料集基本測試
│   ├── pooling_test/             # ODBC 連線池測試
│   └── runtime_test/             # SQL Server 執行期回歸測試
├── benchmarks/                   # 效能測試程式與設定範本
├── docs/                         # 專案文件與測試報告
│   ├── design/                   # 架構決策記錄（ADR）
│   ├── issues/                   # 議題紀錄
│   └── benchmarks/               # 效能測試報告
├── ini/                          # 驅動註冊與連線設定範本
├── boss.json                     # Boss 套件設定
├── ChangesLog.Txt                # 版本異動紀錄
├── README.md                     # 英文說明
└── README_TW.md                  # 繁體中文說明
```
