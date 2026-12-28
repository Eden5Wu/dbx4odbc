# Issue #36: [Bug] 明確指定現代 SQL Server ODBC Driver 時未自動補上 `MARS_Connection=yes`

- **儲存庫**: `Eden5Wu/dbx4odbc`
- **相關單元**:
  - `source/DbxOpenOdbcDriver.pas`（`EnsureValidSqlDriver` 與連線字串正規化流程）
- **狀態**: 已實作 (Implemented — 待 commit / push 與同步 GitHub Issue #36)
- **標籤**: `bug`, `sql-server`, `compatibility`, `connection-string`

---

## 1. 問題描述 (Problem Statement)

`README.md` 與 `README_TW.md` 第 4.4 節已明定 `dbx4odbc` 預設自動為現代 SQL Server 驅動啟用 `MARS_Connection=yes`，以避免單一連線同時開啟多個 Dataset 時觸發 `[HY000] Connection is busy with results for another command`。

然而，檢視 `source/DbxOpenOdbcDriver.pas` 的 3 條連線字串路徑後，發現行為不一致：

1. **ADO/OLE DB 轉譯路徑**（`source/DbxOpenOdbcDriver.pas` 約 L1195-L1200）：
   - **已**自動補上 `MARS_Connection=yes;`（排除舊版 `Driver={SQL Server}` 且未顯式指定時）。
2. **未指定 `Driver=` / `DSN=` 的簡化參數路徑**（`source/DbxOpenOdbcDriver.pas` 約 L1414-L1425）：
   - **已**自動補上 `MARS_Connection=yes;`（排除舊版 `SQL Server` 且未顯式指定時）。
3. **明確指定 `Driver=` 的標準 ODBC 連線字串路徑**（`EnsureValidSqlDriver`，約 L1218-L1260）：
   - **漏補**：當使用者直接傳入 `Driver={SQL Server Native Client 10.0};...`、`Driver={SQL Server Native Client 11.0};...` 或 `Driver={ODBC Driver 17/18 for SQL Server};...` 且該驅動已安裝於本機時，不會自動補上 `MARS_Connection=yes;`。
   - 即使本機未安裝該驅動而觸發替換（`Replaced = True`），目前也僅自動補上 `TrustServerCertificate=yes;`，未補上 `MARS_Connection=yes;`。

註：對於不支援 MARS 的舊版 `sqlsrv32.dll`（`Driver={SQL Server}`），`source/DbxOpenOdbcDriver.pas` 約 L979-L980 已有主動剔除 `MARS_CONNECTION` 屬性的防禦。

---

## 2. 預期行為與修法方向

針對目標為支援 MARS 的現代 SQL Server 驅動（如 `SQL Server Native Client 10.0 / 11.0`、`ODBC Driver 11+ for SQL Server`，排除舊版 `SQL Server`）：

1. 若連線字串**未顯式指定** `MARS_CONNECTION=`，自動補上 `MARS_Connection=yes;`。
2. 若使用者**已顯式指定** `MARS_CONNECTION=no;` 或 `MARS_CONNECTION=yes;`，保留原設定，不強制覆寫。
3. 僅於連線字串組裝階段處理（不更動 `TOdbcConnectionHandle.QueryConnectionMetadata` 與任何 Fetch 熱路徑），確保對連線池與查詢效能 0% 影響。

---

## 3. 實作內容與驗證結果

- **修改檔案**：`source/DbxOpenOdbcDriver.pas`（`EnsureValidSqlDriver`，UTF-8 with BOM 保留確認 `EF BB BF`）。
- **實作細節**：
  - 掃描 `DRIVER=` 與 `MARS_CONNECTION=` Token：
    - 若目標為 SQL Server 驅動（含 `SQL SERVER` 或 `SQL NATIVE CLIENT`），記錄實際生效驅動名稱 `EffectiveSqlDrv`（含未安裝而觸發替換時的新驅動名稱）。
    - 若未顯式指定 `MARS_CONNECTION=` 且生效驅動非舊版 `SQL Server`（`sqlsrv32.dll`），自動於結尾補上 `MARS_Connection=yes;`（並確保分號分隔）。
    - 若使用者已顯式指定 `MARS_CONNECTION=`（例如 `MARS_Connection=no;`），則保留原設定不覆寫。
  - 未更動 `TOdbcConnectionHandle.QueryConnectionMetadata` 與任何 Fetch 熱路徑，效能影響 0%。
- **編譯與測試驗證**：
  - `dcc32` 編譯並執行 `tests/factory/FactorySmoke.dpr`：`FactorySmoke: PASS (offline constructor/property checks)`。
  - `dcc32` 編譯 `packages/DataExplorerProviderTest/DataExplorerProviderTest.dpr`：通過（0 errors）。
  - 註：尚未對實機 SQL Server Native Client 10/11 連線驗證與執行 `git push` 清理暫存檔。
