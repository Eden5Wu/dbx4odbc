# Issue #35: [Feature] 外掛式 MetaDataWriter 實作（以 MSSQL DDL 為參考範本）

- **儲存庫**: `Eden5Wu/dbx4odbc`
- **實作位置**:
  - `lib/metadata/DbxOpenOdbcMetaDataReader.pas`
  - `lib/metadata/DbxOpenOdbcMsSqlMetaData.pas`
  - `packages/DataExplorer/DbxOpenOdbcDataExplorerMetadata.pas`（改為共用 `lib/metadata/`）
  - `tests/metadata_test/MsSqlMetaDataDdlTests.dpr`
- **狀態**: 已實作 (Implemented — `source/` 4 支核心單元維持零變動)
- **標籤**: `enhancement`, `metadata`, `sql-server`, `ddl`

---

## 1. 背景與目標 (Background & Goal)

`dbx4odbc` 屬於通用 ODBC 驅動，核心 4 支單元（`DbxOpenOdbcCore.pas`、`DbxOpenOdbcDriver.pas`、`DbxOpenOdbcDialects.pas`、`OdbcApi.pas`）目前僅實作 14 項唯讀 `DbxMetaData` 查詢命令，未實作 `TDBXMetaDataWriter` 的 DDL 產生功能。

本議題目標為評估並設計**完全外掛於核心之外**的 Metadata DDL 擴充架構：
1. **核心 4 支主程式不動**：確保對既有 SQL 執行、Fetch 熱路徑（Direct String Buffer / Hybrid Fetch / Array DML）與連線池保持 **0% 效能影響**。
2. **以 MSSQL 作為第一階段參考範本**：先補齊 SQL Server 的 `Reader` / `Writer`，驗證 `TDBXBaseMetaDataWriter` 的 DDL 生成流程。
3. **保留未來擴充性**：日後有需求時，可比照 MSSQL 範本逐步新增 PostgreSQL、MySQL 等各資料庫專屬擴充單元。

---

## 2. 初步技術盤點（待進一步驗證）

參考 Delphi RTL（`Data.DBXMSSQLMetaDataWriter.pas`、`Data.DBXOdbcMetaDataReader.pas`）與 Devart（`DbxDevartSQLServerMetaDataWriter.pas`、`DbxDevartSQLServerMetaDataReader.pas`）架構：

1. **Writer 層其實很薄**：絕大多數 `CREATE TABLE` / `ALTER TABLE` / `DROP TABLE` / `CREATE INDEX` 組裝邏輯已內建於 `TDBXBaseMetaDataWriter`，MSSQL Writer 只需覆寫少數關鍵字與旗標（如 `IDENTITY`、`IDENTITY_INSERT`、`sp_rename`、Catalog/Schema 支援與舊版 `MakeSqlDropSecondaryIndex`）。
2. **關鍵缺口在 Reader 層的型別與引號描述**：
   - `TDBXBaseMetaDataWriter` 依賴 `FReader` 提供 `GetDataTypeDescriptions` / `PopulateDataTypes`、`GetSqlIdentifierQuotePrefix/Suffix`、`AreCatalogsSupported`、`AreSchemasSupported` 等資訊。
   - 目前驅動端 `CreateDataTypesMetaDataReader`（`GetDatatypes`）僅回傳空表；第一階段可研究先於外掛的 MSSQL Reader 內建型別描述表，避免修改 `source/`。
3. **相容性與副作用研究項目**：
   - 確認先只支援 `CreateTable` / `DropTable` 時，未實作或未驗證的 `AlterTable` 等方法應如何防呆。
   - 確認 `lib/metadata/` 與 `packages/DataExplorer/` 的共用邊界，避免重複維護 `TDBXOpenOdbcMetaDataReader`。
   - 配合 Issue #34 的 `'DBX4ODBC.MSSQL'` 專屬命名空間進行隔離註冊。

---

## 3. 待研究清單 (Research Checklist)

- [ ] 驗證 `TDBXBaseMetaDataWriter` 呼叫 `FReader` 的完整方法與屬性清單。
- [ ] 整理 MSSQL 最小可用 `TDBXDataTypeDescriptionArray`（對應常用 `TDBXDataTypes`）。
- [ ] 設計離線 DDL SQL 輸出測試（`MakeSqlCreate` / `MakeSqlDrop`）與選用實機驗證流程。
- [ ] 評估與現有 `packages/DataExplorer/DbxOpenOdbcDataExplorerMetadata.pas` 的整合方式。
