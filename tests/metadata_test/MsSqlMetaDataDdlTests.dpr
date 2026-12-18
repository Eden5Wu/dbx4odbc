program MsSqlMetaDataDdlTests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Data.DBXCommon,
  Data.DBXCommonTable,
  Data.DBXDBReaders,
  Data.DBXDataExpressMetaDataProvider,
  Data.DBXMetaDataNames,
  Data.DBXMetaDataProvider,
  Data.DBXMetaDataReader,
  Data.DBXMetaDataWriter,
  Data.DBXMetaDataWriterFactory,
  Data.DBXTypedTableStorage,
  DbxOpenOdbcMetaDataReader in '..\..\lib\metadata\DbxOpenOdbcMetaDataReader.pas',
  DbxOpenOdbcMsSqlMetaData in '..\..\lib\metadata\DbxOpenOdbcMsSqlMetaData.pas';

type
  TTestMetaDataProvider = class(TDBXMetaDataProvider)
  public
    procedure InitForMsSqlOffline;
    property WriterRef: TDBXMetaDataWriter read GetWriter;
  end;

procedure TTestMetaDataProvider.InitForMsSqlOffline;
var
  W: TDBXMetaDataWriter;
  Ctx: TDBXDataExpressProviderWriteableContext;
begin
  W := TDBXMetaDataWriterFactory.CreateWriter(sDbx4OdbcMsSqlProductName);
  Ctx := TDBXDataExpressProviderWriteableContext.Create;
  W.Context := Ctx;
  W.MetaDataReader.Context := Ctx;
  W.MetaDataReader.Version := '15.00.2000';
  SetWriter(W);
end;

procedure AssertTrue(Condition: Boolean; const Msg: string);
begin
  if not Condition then
    raise Exception.Create('Assertion failed: ' + Msg);
end;

procedure AssertContains(const Text, SubStr, Context: string);
begin
  if Pos(SubStr, Text) = 0 then
    raise Exception.CreateFmt('Expected "%s" in %s, got:%s%s',
      [SubStr, Context, sLineBreak, Text]);
end;

procedure TestFactoryAndCapabilities;
var
  Writer: TDBXMetaDataWriter;
begin
  Writer := TDBXMetaDataWriterFactory.CreateWriter(sDbx4OdbcMsSqlProductName);
  try
    AssertTrue(Writer is TDBXOpenOdbcMsSqlMetaDataWriter,
      'CreateWriter must return TDBXOpenOdbcMsSqlMetaDataWriter');
    AssertTrue(Writer.MetaDataReader is TDBXOpenOdbcMsSqlMetaDataReader,
      'MetaDataReader must be TDBXOpenOdbcMsSqlMetaDataReader');
    AssertTrue(Writer.CatalogsSupported, 'CatalogsSupported');
    AssertTrue(Writer.SchemasSupported, 'SchemasSupported');
    AssertTrue(Writer.MultipleStatementsSupported, 'MultipleStatementsSupported');
    AssertTrue(not Writer.SerializedIsolationSupported, 'SerializedIsolationSupported must be False');
    AssertTrue(Writer.SqlAutoIncrementKeyword = 'IDENTITY', 'SqlAutoIncrementKeyword');
    AssertTrue(Writer.SqlAutoIncrementInserts = 'IDENTITY_INSERT', 'SqlAutoIncrementInserts');
    AssertContains(Writer.SqlRenameTable, 'sp_rename', 'SqlRenameTable');
  finally
    Writer.Free;
  end;
  Writeln('[PASS] TestFactoryAndCapabilities');
end;

procedure TestMakeSqlCreateTableAndDropTable;
var
  Provider: TTestMetaDataProvider;
  Table: TDBXMetaDataTable;
  ColId: TDBXInt32Column;
  ColName: TDBXUnicodeVarCharColumn;
  ColAmount: TDBXDecimalColumn;
  ColCreated: TDBXTimeStampColumn;
  ColActive: TDBXBooleanColumn;
  Sql: string;
  Buf: TStringBuilder;
begin
  Provider := TTestMetaDataProvider.Create;
  try
    Provider.InitForMsSqlOffline;
    Table := TDBXMetaDataTable.Create;
    try
      Table.TableName := 'TestUsers';

      ColId := TDBXInt32Column.Create('Id');
      ColId.AutoIncrement := True;
      ColId.Nullable := False;
      Table.AddColumn(ColId);

      ColName := TDBXUnicodeVarCharColumn.Create('Name', 64);
      ColName.Nullable := False;
      Table.AddColumn(ColName);

      ColAmount := TDBXDecimalColumn.Create('Amount', 12, 2);
      ColAmount.Nullable := True;
      Table.AddColumn(ColAmount);

      ColCreated := TDBXTimeStampColumn.Create('CreatedAt');
      ColCreated.Nullable := False;
      Table.AddColumn(ColCreated);

      ColActive := TDBXBooleanColumn.Create('IsActive');
      ColActive.Nullable := False;
      Table.AddColumn(ColActive);

      Sql := Provider.MakeCreateTableSql(Table.TableStorage, Table.ColumnsStorage);
      AssertContains(Sql, 'CREATE TABLE [TestUsers]', 'CREATE TABLE');
      AssertContains(Sql, '[Id] int IDENTITY NOT NULL', 'Id column');
      AssertContains(Sql, '[Name] nvarchar(64) NOT NULL', 'Name column');
      AssertContains(Sql, '[Amount] decimal(12, 2)', 'Amount column');
      AssertContains(Sql, '[CreatedAt] datetime2 NOT NULL', 'CreatedAt column');
      AssertContains(Sql, '[IsActive] bit NOT NULL', 'IsActive column');

      Buf := TStringBuilder.Create;
      try
        Table.TableStorage.AcceptChanges;
        Table.TableStorage.First;
        Table.TableStorage.DeleteRow;
        Provider.WriterRef.MakeSqlDrop(Buf, Table.TableStorage);
        Sql := Buf.ToString;
        AssertContains(Sql, 'DROP TABLE [TestUsers]', 'DROP TABLE');
      finally
        Buf.Free;
      end;
    finally
      Table.Free;
    end;
  finally
    Provider.Free;
  end;
  Writeln('[PASS] TestMakeSqlCreateTableAndDropTable');
end;

procedure TestMakeSqlIndexAndLegacyDrop;
var
  Provider: TTestMetaDataProvider;
  Idx: TDBXMetaDataIndex;
  Buf: TStringBuilder;
  Sql: string;
begin
  Provider := TTestMetaDataProvider.Create;
  try
    Provider.InitForMsSqlOffline;
    Idx := TDBXMetaDataIndex.Create;
    Buf := TStringBuilder.Create;
    try
      Idx.TableName := 'TestUsers';
      Idx.IndexName := 'IX_TestUsers_Name';
      Idx.Unique := False;
      Idx.AddColumn('Name', True);

      Provider.WriterRef.MakeSqlCreate(Buf, Idx.IndexesStorage, Idx.IndexColumnsStorage);
      Sql := Buf.ToString;
      AssertContains(Sql, 'CREATE INDEX [IX_TestUsers_Name] ON [TestUsers]', 'CREATE INDEX');
      AssertContains(Sql, '([Name])', 'CREATE INDEX columns');

      // Modern SQL Server (>= 09.00.0000): DROP INDEX [Ix] ON [Table]
      Buf.Clear;
      Provider.WriterRef.MetaDataReader.Version := '15.00.2000';
      Idx.IndexesStorage.First;
      Provider.WriterRef.MakeSqlDrop(Buf, Idx.IndexesStorage);
      Sql := Buf.ToString;
      AssertContains(Sql, 'DROP INDEX [IX_TestUsers_Name] ON [TestUsers]', 'Modern DROP INDEX');

      // Legacy SQL Server (< 09.00.0000): DROP INDEX [Table].[Ix]
      Buf.Clear;
      Provider.WriterRef.MetaDataReader.Version := '08.00.0000';
      Idx.IndexesStorage.First;
      Provider.WriterRef.MakeSqlDrop(Buf, Idx.IndexesStorage);
      Sql := Buf.ToString;
      AssertContains(Sql, 'DROP INDEX [TestUsers].[IX_TestUsers_Name]', 'Legacy DROP INDEX');
    finally
      Buf.Free;
      Idx.Free;
    end;
  finally
    Provider.Free;
  end;
  Writeln('[PASS] TestMakeSqlIndexAndLegacyDrop');
end;

begin
  try
    TestFactoryAndCapabilities;
    TestMakeSqlCreateTableAndDropTable;
    TestMakeSqlIndexAndLegacyDrop;
    Writeln('MsSqlMetaDataDdlTests: ALL PASSED');
  except
    on E: Exception do
    begin
      Writeln('[FAIL] ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
