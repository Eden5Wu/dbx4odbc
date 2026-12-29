unit DbxOpenOdbcExplorerMetadata;

{
  DBX4ODBC Data Explorer IDE 唯讀中繼資料讀取層
  透過 DBX4 原生 TDBXConnectionFactory 動態載入 DbxOpenOdbcDataExplorer280.bpl，
  避免在 IDE 程序內重複編入 source/ 核心驅動單元。
}

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Data.DBXCommon,
  Data.DBXMetaDataNames;

type
  TDEObjectKind = (okTables, okViews, okSynonyms, okProcedures);

  TDETableObjectInfo = record
    CatalogName: string;
    SchemaName: string;
    ObjectName: string;
    ObjectType: string;
    function DisplayName: string;
    function QualifiedIdentifier: string;
  end;

  TDEColumnInfo = record
    ColumnName: string;
    TypeName: string;
    Precision: Integer;
    Scale: Integer;
    Nullable: Boolean;
    function DisplayName: string;
  end;

  TDEPreviewData = record
    Columns: TArray<string>;
    Rows: TArray<TArray<string>>;
    Truncated: Boolean;
  end;

  TDbx4OdbcMetadataSession = class
  private
    FConnection: TDBXConnection;
    function GetStringField(AReader: TDBXReader; const AFieldName: string): string;
    function GetIntField(AReader: TDBXReader; const AFieldName: string; ADefault: Integer = 0): Integer;
    function GetBoolField(AReader: TDBXReader; const AFieldName: string; ADefault: Boolean = True): Boolean;
    function QueryObjects(const ACmdName, ANameField, ATypeField: string): TArray<TDETableObjectInfo>;
  public
    destructor Destroy; override;
    function IsConnected: Boolean;
    procedure Open(const AParams: TStrings);
    procedure Close;
    function GetObjects(AKind: TDEObjectKind): TArray<TDETableObjectInfo>;
    function GetColumns(const AObject: TDETableObjectInfo): TArray<TDEColumnInfo>;
    function PreviewData(const AObject: TDETableObjectInfo; AMaxRows: Integer = 100): TDEPreviewData;
  end;

function ResolveDbx4OdbcDriverBplPath: string;

implementation

uses
  Winapi.Windows,
  System.IOUtils;

function GetCurrentModuleDir: string;
var
  LModName: string;
begin
  LModName := GetModuleName(HInstance);
  if LModName <> '' then
    Result := IncludeTrailingPathDelimiter(ExtractFilePath(LModName))
  else
    Result := '';
end;

{ TDETableObjectInfo }

function TDETableObjectInfo.DisplayName: string;
begin
  if (CatalogName <> '') and (SchemaName <> '') then
    Result := CatalogName + '.' + SchemaName + '.' + ObjectName
  else if SchemaName <> '' then
    Result := SchemaName + '.' + ObjectName
  else
    Result := ObjectName;
end;

function TDETableObjectInfo.QualifiedIdentifier: string;
begin
  if SchemaName <> '' then
    Result := SchemaName + '.' + ObjectName
  else
    Result := ObjectName;
end;

{ TDEColumnInfo }

function TDEColumnInfo.DisplayName: string;
begin
  Result := ColumnName;
  if TypeName <> '' then
  begin
    if (Precision > 0) and (Scale > 0) then
      Result := Format('%s (%s(%d,%d))', [ColumnName, TypeName, Precision, Scale])
    else if Precision > 0 then
      Result := Format('%s (%s(%d))', [ColumnName, TypeName, Precision])
    else
      Result := Format('%s (%s)', [ColumnName, TypeName]);
  end;
  if not Nullable then
    Result := Result + ' NOT NULL';
end;

{ TDbx4OdbcMetadataSession }

destructor TDbx4OdbcMetadataSession.Destroy;
begin
  Close;
  inherited;
end;

function TDbx4OdbcMetadataSession.IsConnected: Boolean;
begin
  Result := (FConnection <> nil) and FConnection.IsOpen;
end;

function ResolveDbx4OdbcDriverBplPath: string;
const
  SDriverBplName = 'DbxOpenOdbcDataExplorer280.bpl';
var
  LBaseDir: string;
  LCandidates: array[0..2] of string;
  I: Integer;
begin
  Result := '';
  LBaseDir := GetCurrentModuleDir;
  if LBaseDir = '' then
    Exit;

  LCandidates[0] := TPath.Combine(LBaseDir, SDriverBplName);
  LCandidates[1] := TPath.GetFullPath(TPath.Combine(LBaseDir, '..\..\..\..\DataExplorer\bin\Win32\Release\' + SDriverBplName));
  LCandidates[2] := TPath.GetFullPath(TPath.Combine(LBaseDir, '..\..\..\..\DataExplorer\' + SDriverBplName));

  for I := Low(LCandidates) to High(LCandidates) do
    if FileExists(LCandidates[I]) then
      Exit(LCandidates[I]);
end;

procedure TDbx4OdbcMetadataSession.Open(const AParams: TStrings);
var
  LProps: TDBXProperties;
  I: Integer;
  LKey, LValue, LDriverBpl: string;
begin
  Close;
  LDriverBpl := ResolveDbx4OdbcDriverBplPath;
  if LDriverBpl = '' then
    raise Exception.CreateFmt(
      'DbxOpenOdbcDataExplorer280.bpl not found.'#13#10 +
      'Please place DbxOpenOdbcDataExplorer280.bpl in the same folder as this IDE package:'#13#10'%s',
      [GetCurrentModuleDir]);

  LProps := TDBXProperties.Create;
  try
    if AParams <> nil then
    begin
      for I := 0 to AParams.Count - 1 do
      begin
        LKey := Trim(AParams.Names[I]);
        if LKey = '' then
          Continue;
        { 嚴禁傳入 MetaDataPackageLoader，避免 Win32 error 87 / 展開 AV }
        if SameText(LKey, TDBXPropertyNames.MetaDataPackageLoader) then
          Continue;
        { 略過 DriverName / ConnectionName / DriverPackageLoader，避免 DBX 讀到 dbxdrivers.ini 舊路徑 }
        if SameText(LKey, TDBXPropertyNames.DriverName) or
           SameText(LKey, TDBXPropertyNames.ConnectionName) or
           SameText(LKey, TDBXPropertyNames.DriverPackageLoader) then
          Continue;
        LValue := AParams.ValueFromIndex[I];
        LProps.Values[LKey] := LValue;
      end;
    end;

    { 直接指定完整的 DriverPackageLoader（類別,絕對路徑），避免退回 DBXCommonDriver280.bpl 引發 AV }
    LProps.Values[TDBXPropertyNames.DriverUnit] := 'DbxOpenOdbcDriver';
    LProps.Values[TDBXPropertyNames.DriverPackageLoader] :=
      'TDBXOpenOdbcDriverLoaderNative,' + LDriverBpl;

    FConnection := TDBXConnectionFactory.GetConnectionFactory.GetConnection(LProps);
  finally
    LProps.Free;
  end;
end;

procedure TDbx4OdbcMetadataSession.Close;
begin
  if FConnection <> nil then
  begin
    try
      if FConnection.IsOpen then
        FConnection.Close;
    except
      { 關閉連線時吞掉非致命錯誤，避免影響 IDE 卸載 }
    end;
    FreeAndNil(FConnection);
  end;
end;

function TDbx4OdbcMetadataSession.GetStringField(AReader: TDBXReader; const AFieldName: string): string;
var
  LOrd: Integer;
begin
  Result := '';
  if AReader = nil then
    Exit;
  LOrd := AReader.GetOrdinal(AFieldName);
  if (LOrd >= 0) and (not AReader.Value[LOrd].IsNull) then
    Result := Trim(AReader.Value[LOrd].AsString);
end;

function TDbx4OdbcMetadataSession.GetIntField(AReader: TDBXReader; const AFieldName: string; ADefault: Integer): Integer;
var
  LOrd: Integer;
begin
  Result := ADefault;
  if AReader = nil then
    Exit;
  LOrd := AReader.GetOrdinal(AFieldName);
  if (LOrd >= 0) and (not AReader.Value[LOrd].IsNull) then
    Result := AReader.Value[LOrd].AsInt32;
end;

function TDbx4OdbcMetadataSession.GetBoolField(AReader: TDBXReader; const AFieldName: string; ADefault: Boolean): Boolean;
var
  LOrd: Integer;
begin
  Result := ADefault;
  if AReader = nil then
    Exit;
  LOrd := AReader.GetOrdinal(AFieldName);
  if (LOrd >= 0) and (not AReader.Value[LOrd].IsNull) then
    Result := AReader.Value[LOrd].AsBoolean;
end;

function IsSystemObject(const AItem: TDETableObjectInfo): Boolean;
begin
  Result :=
    SameText(AItem.SchemaName, 'sys') or
    SameText(AItem.SchemaName, 'INFORMATION_SCHEMA') or
    (Pos('SYSTEM', UpperCase(AItem.ObjectType)) > 0);
end;

function TDbx4OdbcMetadataSession.QueryObjects(const ACmdName, ANameField, ATypeField: string): TArray<TDETableObjectInfo>;
var
  LCmd: TDBXCommand;
  LReader: TDBXReader;
  LList: TList<TDETableObjectInfo>;
  LItem: TDETableObjectInfo;
begin
  Result := nil;
  if not IsConnected then
    Exit;

  LList := TList<TDETableObjectInfo>.Create;
  try
    LCmd := FConnection.CreateCommand;
    try
      LCmd.CommandType := TDBXCommandTypes.DbxMetaData;
      LCmd.Text := ACmdName;
      LReader := LCmd.ExecuteQuery;
      try
        while (LReader <> nil) and LReader.Next do
        begin
          LItem.CatalogName := GetStringField(LReader, 'CatalogName');
          LItem.SchemaName := GetStringField(LReader, 'SchemaName');
          LItem.ObjectName := GetStringField(LReader, ANameField);
          if ATypeField <> '' then
            LItem.ObjectType := GetStringField(LReader, ATypeField)
          else
            LItem.ObjectType := '';
          if (LItem.ObjectName <> '') and (not IsSystemObject(LItem)) then
            LList.Add(LItem);
        end;
      finally
        LReader.Free;
      end;
    finally
      LCmd.Free;
    end;
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

function TDbx4OdbcMetadataSession.GetObjects(AKind: TDEObjectKind): TArray<TDETableObjectInfo>;
begin
  case AKind of
    okTables:
      Result := QueryObjects(TDBXMetaDataCommands.GetTables, 'TableName', 'TableType');
    okViews:
      Result := QueryObjects(TDBXMetaDataCommands.GetViews, 'TableName', 'TableType');
    okSynonyms:
      Result := QueryObjects(TDBXMetaDataCommands.GetSynonyms, 'SynonymName', '');
    okProcedures:
      Result := QueryObjects(TDBXMetaDataCommands.GetProcedures, 'ProcedureName', 'ProcedureType');
  else
    Result := nil;
  end;
end;

function TDbx4OdbcMetadataSession.GetColumns(const AObject: TDETableObjectInfo): TArray<TDEColumnInfo>;
var
  LCmd: TDBXCommand;
  LReader: TDBXReader;
  LList: TList<TDEColumnInfo>;
  LItem: TDEColumnInfo;
begin
  Result := nil;
  if not IsConnected then
    Exit;

  LList := TList<TDEColumnInfo>.Create;
  try
    LCmd := FConnection.CreateCommand;
    try
      LCmd.CommandType := TDBXCommandTypes.DbxMetaData;
      LCmd.Text := TDBXMetaDataCommands.GetColumns + ' ' + AObject.QualifiedIdentifier;
      LReader := LCmd.ExecuteQuery;
      try
        while (LReader <> nil) and LReader.Next do
        begin
          LItem.ColumnName := GetStringField(LReader, 'ColumnName');
          LItem.TypeName := GetStringField(LReader, 'TypeName');
          LItem.Precision := GetIntField(LReader, 'Precision', 0);
          LItem.Scale := GetIntField(LReader, 'Scale', 0);
          LItem.Nullable := GetBoolField(LReader, 'IsNullable', True);
          if LItem.ColumnName <> '' then
            LList.Add(LItem);
        end;
      finally
        LReader.Free;
      end;
    finally
      LCmd.Free;
    end;
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

function TDbx4OdbcMetadataSession.PreviewData(const AObject: TDETableObjectInfo; AMaxRows: Integer): TDEPreviewData;
var
  LCmd: TDBXCommand;
  LReader: TDBXReader;
  LRows: TList<TArray<string>>;
  LRow: TArray<string>;
  LColCount, I: Integer;
begin
  Result.Columns := nil;
  Result.Rows := nil;
  Result.Truncated := False;
  if (not IsConnected) or (AMaxRows <= 0) then
    Exit;

  LRows := TList<TArray<string>>.Create;
  try
    LCmd := FConnection.CreateCommand;
    try
      LCmd.Text := 'SELECT * FROM ' + AObject.DisplayName;
      LReader := LCmd.ExecuteQuery;
      try
        if LReader = nil then
          Exit;
        LColCount := LReader.ColumnCount;
        SetLength(Result.Columns, LColCount);
        for I := 0 to LColCount - 1 do
          Result.Columns[I] := LReader.ValueType[I].Name;

        while LReader.Next do
        begin
          if LRows.Count >= AMaxRows then
          begin
            Result.Truncated := True;
            Break;
          end;
          SetLength(LRow, LColCount);
          for I := 0 to LColCount - 1 do
          begin
            if LReader.Value[I].IsNull then
              LRow[I] := '(NULL)'
            else
              LRow[I] := LReader.Value[I].AsString;
          end;
          LRows.Add(LRow);
        end;
      finally
        LReader.Free;
      end;
    finally
      LCmd.Free;
    end;
    Result.Rows := LRows.ToArray;
  finally
    LRows.Free;
  end;
end;

end.
