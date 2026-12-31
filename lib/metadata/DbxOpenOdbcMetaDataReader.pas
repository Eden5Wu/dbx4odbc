{
  Open DBX4 ODBC Driver Remastered (dbx4odbc)
  Optional Runtime & Design-Time Metadata Reader / Base Writer

  Provides TDBXOpenOdbcMetaDataReader (12 DbxMetaData catalog queries) and
  TDBXOpenOdbcBaseMetaDataWriter as an optional extension outside source/.
}
unit DbxOpenOdbcMetaDataReader;

interface

uses
  {$IF CompilerVersion >= 23.0}
  System.SysUtils,
  System.Classes,
  Data.DBXCommon,
  Data.DBXCommonTable,
  Data.DBXMetaDataNames,
  Data.DBXMetaDataReader,
  Data.DBXMetaDataWriter,
  Data.DBXMetaDataCommandFactory;{$ELSE}
  SysUtils,
  Classes,
  DBXCommon,
  DBXCommonTable,
  DBXMetaDataNames,
  DBXMetaDataReader,
  DBXMetaDataWriter,
  DBXMetaDataCommandFactory;{$IFEND}

type
  { Shared Metadata Reader: dispatches DbxMetaData commands via TDBXConnection }
  TDBXOpenOdbcMetaDataReader = class(TDBXBaseMetaDataReader)
  private
    function ExecuteMetadataCommand(const CommandStr, CollectionName: string;
      const TargetColumns: TDBXValueTypeArray): TDBXTable;
  protected
    function AreCatalogsSupported: Boolean; {$IF CompilerVersion >= 23.0}override;{$IFEND}
    function AreSchemasSupported: Boolean; {$IF CompilerVersion >= 23.0}override;{$IFEND}
    function GetSqlIdentifierQuoteChar: string; override;
    function GetSqlIdentifierQuotePrefix: string; override;
    function GetSqlIdentifierQuoteSuffix: string; override;
    function IsQuotedIdentifiersSupported: Boolean; override;
  public
    function FetchCatalogs: TDBXTable; override;
    function FetchSchemas(const Catalog: string): TDBXTable; override;
    function FetchTables(const Catalog: string; const Schema: string;
      const TableName: string; const TableType: string): TDBXTable; override;
    function FetchViews(const Catalog: string; const Schema: string;
      const View: string): TDBXTable; override;
    function FetchSynonyms(const Catalog: string; const Schema: string;
      const Synonym: string): TDBXTable; override;
    function FetchColumns(const Catalog: string; const Schema: string;
      const Table: string): TDBXTable; override;
    function FetchIndexes(const Catalog: string; const Schema: string;
      const Table: string): TDBXTable; override;
    function FetchIndexColumns(const Catalog: string; const Schema: string;
      const Table: string; const Index: string): TDBXTable; override;
    function FetchForeignKeys(const Catalog: string; const Schema: string;
      const Table: string): TDBXTable; override;
    function FetchForeignKeyColumns(const Catalog: string; const Schema: string;
      const Table: string; const ForeignKeyName: string; const PrimaryCatalog: string;
      const PrimarySchema: string; const PrimaryTable: string;
      const PrimaryKeyName: string): TDBXTable; override;
    function FetchProcedures(const Catalog: string; const Schema: string;
      const ProcedureName: string; const ProcedureType: string): TDBXTable; override;
    function FetchProcedureParameters(const Catalog: string; const Schema: string;
      const Proc: string; const Parameter: string): TDBXTable; override;
  end;

  { Base Metadata Writer: attaches TDBXOpenOdbcMetaDataReader by default }
  TDBXOpenOdbcBaseMetaDataWriter = class(TDBXBaseMetaDataWriter)
  public
    constructor Create;
    procedure Open; override;
  end;

implementation

uses
  {$IF CompilerVersion >= 23.0}Data.DBXDBReaders{$ELSE}DBXDBReaders{$IFEND};

{$IF CompilerVersion < 23.0}
type
  TDBXDataExpressProviderContextAccess = class(TDBXDataExpressProviderContext);
{$IFEND}

{ TDBXOpenOdbcBaseMetaDataWriter }

constructor TDBXOpenOdbcBaseMetaDataWriter.Create;
begin
  inherited Create;
  Open;
end;

procedure TDBXOpenOdbcBaseMetaDataWriter.Open;
begin
  if FReader = nil then
    FReader := TDBXOpenOdbcMetaDataReader.Create;
end;

{ TDBXOpenOdbcMetaDataReader }

function TDBXOpenOdbcMetaDataReader.AreCatalogsSupported: Boolean;
begin
  Result := True;
end;

function TDBXOpenOdbcMetaDataReader.AreSchemasSupported: Boolean;
begin
  Result := True;
end;

function TDBXOpenOdbcMetaDataReader.GetSqlIdentifierQuoteChar: string;
begin
  Result := '"';
end;

function TDBXOpenOdbcMetaDataReader.GetSqlIdentifierQuotePrefix: string;
begin
  Result := '"';
end;

function TDBXOpenOdbcMetaDataReader.GetSqlIdentifierQuoteSuffix: string;
begin
  Result := '"';
end;

function TDBXOpenOdbcMetaDataReader.IsQuotedIdentifiersSupported: Boolean;
begin
  Result := True;
end;

function TDBXOpenOdbcMetaDataReader.ExecuteMetadataCommand(
  const CommandStr, CollectionName: string;
  const TargetColumns: TDBXValueTypeArray): TDBXTable;
var
  Conn: TDBXConnection;
  Cmd: TDBXCommand;
  Reader: TDBXReader;
  MemTable: TDBXMemoryTable;
  I, SrcOrd: Integer;
  ColName: string;
begin
  Result := nil;
  if Context = nil then
    Exit;

  {$IF CompilerVersion >= 23.0}
  Conn := TDBXDataExpressProviderContext(Context).Connection;
  {$ELSE}
  Conn := TDBXDataExpressProviderContextAccess(Context).FConnection;
  {$IFEND}
  if Conn = nil then
    Exit;

  Cmd := Conn.CreateCommand;
  try
    Cmd.CommandType := TDBXCommandTypes.DbxMetaData;
    Cmd.Text := CommandStr;

    Reader := Cmd.ExecuteQuery;
    if Reader <> nil then
    begin
      try
        MemTable := TDBXMemoryTable.Create;
        MemTable.DBXTableName := CollectionName;
        MemTable.Columns := TargetColumns;

        while Reader.Next do
        begin
          MemTable.Insert;
          for I := 0 to Length(TargetColumns) - 1 do
          begin
            ColName := TargetColumns[I].Name;
            SrcOrd := Reader.GetOrdinal(ColName);

            // Fallback mapping when source exposes TableName for ViewName
            if (SrcOrd < 0) and SameText(ColName, 'ViewName') then
              SrcOrd := Reader.GetOrdinal('TableName');

            if (SrcOrd < 0) and (I < Reader.ColumnCount) then
              SrcOrd := I;

            if (SrcOrd >= 0) and (not Reader.Value[SrcOrd].IsNull) then
              MemTable.Value[I].SetValue(Reader.Value[SrcOrd])
            else
              MemTable.Value[I].SetNull;
          end;
          MemTable.Post;
        end;

        MemTable.First;
        Result := MemTable;
      finally
        Reader.Free;
      end;
    end;
  finally
    Cmd.Free;
  end;
end;

function TDBXOpenOdbcMetaDataReader.FetchCatalogs: TDBXTable;
begin
  Result := ExecuteMetadataCommand(TDBXMetaDataCommands.GetCatalogs,
    TDBXMetaDataCollectionName.Catalogs,
    TDBXMetaDataCollectionColumns.CreateCatalogsColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchSchemas(const Catalog: string): TDBXTable;
begin
  Result := ExecuteMetadataCommand(TDBXMetaDataCommands.GetSchemas + ' ' + Catalog,
    TDBXMetaDataCollectionName.Schemas,
    TDBXMetaDataCollectionColumns.CreateSchemasColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchTables(const Catalog, Schema,
  TableName, TableType: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetTables;
  if TableName <> '' then
    Cmd := Cmd + ' ' + TableName;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.Tables,
    TDBXMetaDataCollectionColumns.CreateTablesColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchViews(const Catalog, Schema,
  View: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetViews;
  if View <> '' then
    Cmd := Cmd + ' ' + View;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.Views,
    TDBXMetaDataCollectionColumns.CreateViewsColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchProcedures(const Catalog, Schema,
  ProcedureName, ProcedureType: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetProcedures;
  if ProcedureName <> '' then
    Cmd := Cmd + ' ' + ProcedureName
  else
    Cmd := Cmd + ' %';

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.Procedures,
    TDBXMetaDataCollectionColumns.CreateProceduresColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchSynonyms(const Catalog, Schema,
  Synonym: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetSynonyms;
  if (Catalog <> '') or (Schema <> '') or (Synonym <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Synonym;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.Synonyms,
    TDBXMetaDataCollectionColumns.CreateSynonymsColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchColumns(const Catalog, Schema,
  Table: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetColumns;
  if (Catalog <> '') or (Schema <> '') or (Table <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Table;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.Columns,
    TDBXMetaDataCollectionColumns.CreateColumnsColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchIndexes(const Catalog, Schema,
  Table: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetIndexes;
  if (Catalog <> '') or (Schema <> '') or (Table <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Table;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.Indexes,
    TDBXMetaDataCollectionColumns.CreateIndexesColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchIndexColumns(const Catalog, Schema,
  Table, Index: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetIndexColumns;
  if (Catalog <> '') or (Schema <> '') or (Table <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Table;
  if Index <> '' then
    Cmd := Cmd + ' ' + Index;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.IndexColumns,
    TDBXMetaDataCollectionColumns.CreateIndexColumnsColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchForeignKeys(const Catalog, Schema,
  Table: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetForeignKeys;
  if (Catalog <> '') or (Schema <> '') or (Table <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Table;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.ForeignKeys,
    TDBXMetaDataCollectionColumns.CreateForeignKeysColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchForeignKeyColumns(const Catalog,
  Schema, Table, ForeignKeyName, PrimaryCatalog, PrimarySchema, PrimaryTable,
  PrimaryKeyName: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetForeignKeyColumns;
  if (Catalog <> '') or (Schema <> '') or (Table <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Table;
  if ForeignKeyName <> '' then
    Cmd := Cmd + ' ' + ForeignKeyName;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.ForeignKeyColumns,
    TDBXMetaDataCollectionColumns.CreateForeignKeyColumnsColumns);
end;

function TDBXOpenOdbcMetaDataReader.FetchProcedureParameters(const Catalog,
  Schema, Proc, Parameter: string): TDBXTable;
var
  Cmd: string;
begin
  Cmd := TDBXMetaDataCommands.GetProcedureParameters;
  if (Catalog <> '') or (Schema <> '') or (Proc <> '') then
    Cmd := Cmd + ' ' + Catalog + '.' + Schema + '.' + Proc;
  if Parameter <> '' then
    Cmd := Cmd + ' ' + Parameter;

  Result := ExecuteMetadataCommand(Cmd,
    TDBXMetaDataCollectionName.ProcedureParameters,
    TDBXMetaDataCollectionColumns.CreateProcedureParametersColumns);
end;

end.
