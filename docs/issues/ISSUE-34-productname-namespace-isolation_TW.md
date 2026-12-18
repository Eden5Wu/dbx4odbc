# Issue #34: [Architecture] ProductName 專屬命名空間隔離（避免與官方 DBX / Devart 工廠註冊衝突）

- **儲存庫**: `Eden5Wu/dbx4odbc`
- **相關單元**:
  - `source/DbxOpenOdbcDriver.pas` (`TDBXOpenOdbcConnectionNative.GetProductName`)
  - `packages/DataExplorer/DbxOpenOdbcDataExplorerMetadata.pas` (`TDBXMetaDataWriterFactory.RegisterWriter`)
  - `lib/factory/DBX4ODBC.Factory.pas` (`DBXGetMetaProvider`)
- **狀態**: 已實作 (Implemented — 驅動與工廠註冊已雙邊對齊為 `'DBX4ODBC.MSSQL'`)
- **標籤**: `architecture`, `metadata`, `compatibility`

---

## 1. 問題描述 (Problem Statement)

Delphi RTL 的 `TDBXMetaDataWriterFactory`（`Data.DBXMetaDataWriterFactory.pas`）採用全域字典管理，且 `RegisterWriter` 使用「先註冊者贏、後註冊者靜默跳過」的機制：

```pascal
if not FProviderRegistry.ContainsKey(DialectName) then
  FProviderRegistry.Add(DialectName, WriterClass);
```

同時，`TDBXDataExpressMetaDataProvider.Open` 會以 `FConnection.ProductName`（當 `DriverName <> 'Odbc'` 時）作為 Key 向 `TDBXMetaDataWriterFactory.CreateWriter` 查詢對應的 `Writer`。

目前 `dbx4odbc` 連線 SQL Server 時，`GetProductName` 回傳 `FOdbcConn.DbmsName`（即 `'Microsoft SQL Server'`），而 Data Explorer 套件亦向工廠註冊 `'Microsoft SQL Server'`。若同一個 Process（例如 Delphi IDE 或混用多種驅動的應用程式）已先行載入官方 `Data.DBXMSSQLMetaData` / `Data.DbxMSSQL`，`'Microsoft SQL Server'` 會被官方驅動搶先佔用，導致 `dbx4odbc` 自訂的 Metadata Writer 被靜默忽略。

---

## 2. 設計方向 (Proposed Naming Namespace)

比照 `lib/factory/` 的 `DBX4ODBC.<DBMS>` 命名慣例（例如 `DBX4ODBC.MSSQL.Factory.pas`），並參考 Devart 以 `'DevartSQLServer'` 避開官方 `'Microsoft SQL Server'` 衝突的隔離策略，改採專屬命名空間：

- SQL Server: `'DBX4ODBC.MSSQL'`
- 未來擴充預留: `'DBX4ODBC.PGSQL'`、`'DBX4ODBC.MYSQL'`、`'DBX4ODBC.SQLITE'` 等

### 實作結論（雙邊對齊 `'DBX4ODBC.MSSQL'`）
- **決策理由**：若僅改寫工廠註冊而不改 `GetProductName`，原廠 `TDBXDataExpressMetaDataProvider.Open` 與 IDE Data Explorer 仍會以 `'Microsoft SQL Server'` 查詢而無法自動命中；因此採驅動端與工廠註冊端同步對齊為 `'DBX4ODBC.MSSQL'`。
- **驅動端（`source/DbxOpenOdbcDriver.pas`）**：`TDBXOpenOdbcConnectionNative.GetProductName` 當 `FOdbcConn.Dialect is TSqlServerDialect` 時回傳 `'DBX4ODBC.MSSQL'`（對既有查詢、連線池與 Fetch 熱路徑 0% 效能影響）。
- **工廠註冊端**：將 `packages/DataExplorer/DbxOpenOdbcDataExplorerMetadata.pas`（及 `packages/DataExplorerD12Test`、`packages/DataExplorerProviderTest` 測試副本）的註冊名稱同步改為 `'DBX4ODBC.MSSQL'`。
- **驗證**：`FactorySmoke.dpr`、`DataExplorerProviderTest.dpr` 皆通過 `dcc32` 編譯，且 `FactorySmoke.exe` 離線測試通過。
