unit DbxOpenOdbcExplorerPlugin;

{
  DBX4ODBC Data Explorer IDE 獨立支線外掛（Design-time Package）
  透過 ToolsAPI 的 IOTADataExplorerService.RegisterRootNode 在 Delphi IDE
  Data Explorer 中建立與 FireDAC / dbExpress 並列的頂層「DBX4ODBC」節點。

  第二階段功能：
  - 頂層節點 "DBX4ODBC"（右鍵 Refresh 重新載入 dbxconnections.ini）
  - 連線子節點（右鍵 Connect / Disconnect / Refresh）
  - 展開連線後延遲讀取 Tables / Views / Synonyms / Procedures 四大分類
  - 展開 Table / View 時延遲讀取欄位清單（Columns）
  - 卸載套件時自動關閉所有開啟中的連線並解除註冊根節點
}

interface

uses
  System.SysUtils,
  System.Classes,
  System.Rtti,
  System.IniFiles,
  System.Win.Registry,
  Winapi.Windows,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.Dialogs,
  Vcl.ExtCtrls,
  Data.DBXCommon,
  Data.SqlExpr,
  VCLEditors,
  ToolsAPI,
  DataExplorerAPI,
  DbxOpenOdbcConnDialog,
  DbxOpenOdbcViewFrame,
  DbxOpenOdbcExplorerMetadata;

type
  TDbx4OdbcRootNode = class;
  TDbx4OdbcConnectionNode = class;
  TDbx4OdbcCategoryNode = class;

  TDECommandAction = (
    caRootAddConnection,
    caRootRefresh,
    caConnConnect,
    caConnDisconnect,
    caConnEdit,
    caConnDelete,
    caConnRefresh,
    caCatRefresh,
    caObjView,
    caObjRefresh
  );

  TDbx4OdbcCommand = class(TInterfacedObject, IOTADataExplorerCommand)
  private
    FOwnerNode: TObject;
    FAction: TDECommandAction;
    FCaption: string;
  public
    constructor Create(AOwnerNode: TObject; AAction: TDECommandAction; const ACaption: string);
    procedure Execute(AItem: IOTADataExplorerItem; AScopes: TScopesArray);
    procedure Update(AItem: IOTADataExplorerItem; AScopes: TScopesArray);
    function GetCaption: string;
    function GetEnabled: Boolean;
    function GetVisible: Boolean;
  end;

  TDbx4OdbcColumnNode = class(TInterfacedObject,
    IOTADataExplorerItem,
    IOTADataExplorerStaticNodeItem)
  private
    FInfo: TDEColumnInfo;
  public
    constructor Create(const AInfo: TDEColumnInfo);
    function IsRoot: Boolean;
    function GetEnabled(AScopesArray: TScopesArray): Boolean;
    function GetEnabledValue: TDEValueRec;
    function GetNameValue: TDEValueRec;
    function GetIdentityValue: TDEValueRec;
    function GetCommandsArray: TDECommandsArray;
    function GetItemsArray: TDEItemsArray;
    function GetItemCount: Integer;
    function GetScopesArray: TScopesArray;
    function EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
    function GetImageIndex: Integer;
    function GetDisplayNameValue: TDEValueRec;
    function GetImageIndexValue: TDEValueRec;
    function GetObjectValue: TDEValueRec;
    function GetComponentStreamsArray: TDEComponentStreamArray;
  end;

  TDbx4OdbcObjectNode = class(TInterfacedObject,
    IOTADataExplorerItem,
    IOTADataExplorerStaticNodeItem)
  private
    FConnNode: TDbx4OdbcConnectionNode;
    FKind: TDEObjectKind;
    FInfo: TDETableObjectInfo;
    FColumns: TDEItemsArray;
    FCommands: TDECommandsArray;
    FLoaded: Boolean;
    procedure EnsureColumnsLoaded;
  public
    constructor Create(AConnNode: TDbx4OdbcConnectionNode; AKind: TDEObjectKind; const AInfo: TDETableObjectInfo);
    procedure ReloadColumns;
    procedure PreviewObjectData;
    function IsRoot: Boolean;
    function GetEnabled(AScopesArray: TScopesArray): Boolean;
    function GetEnabledValue: TDEValueRec;
    function GetNameValue: TDEValueRec;
    function GetIdentityValue: TDEValueRec;
    function GetCommandsArray: TDECommandsArray;
    function GetItemsArray: TDEItemsArray;
    function GetItemCount: Integer;
    function GetScopesArray: TScopesArray;
    function EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
    function GetImageIndex: Integer;
    function GetDisplayNameValue: TDEValueRec;
    function GetImageIndexValue: TDEValueRec;
    function GetObjectValue: TDEValueRec;
    function GetComponentStreamsArray: TDEComponentStreamArray;
  end;

  TDbx4OdbcCategoryNode = class(TInterfacedObject,
    IOTADataExplorerItem,
    IOTADataExplorerStaticNodeItem)
  private
    FConnNode: TDbx4OdbcConnectionNode;
    FKind: TDEObjectKind;
    FCaption: string;
    FItems: TDEItemsArray;
    FCommands: TDECommandsArray;
    FLoaded: Boolean;
    procedure EnsureLoaded;
  public
    constructor Create(AConnNode: TDbx4OdbcConnectionNode; AKind: TDEObjectKind);
    procedure Reload;
    function IsRoot: Boolean;
    function GetEnabled(AScopesArray: TScopesArray): Boolean;
    function GetEnabledValue: TDEValueRec;
    function GetNameValue: TDEValueRec;
    function GetIdentityValue: TDEValueRec;
    function GetCommandsArray: TDECommandsArray;
    function GetItemsArray: TDEItemsArray;
    function GetItemCount: Integer;
    function GetScopesArray: TScopesArray;
    function EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
    function GetImageIndex: Integer;
    function GetDisplayNameValue: TDEValueRec;
    function GetImageIndexValue: TDEValueRec;
    function GetObjectValue: TDEValueRec;
    function GetComponentStreamsArray: TDEComponentStreamArray;
  end;

  TDbx4OdbcConnectionNode = class(TInterfacedObject,
    IOTADataExplorerItem,
    IOTADataExplorerStaticNodeItem)
  private
    FConnectionName: string;
    FRootNode: TDbx4OdbcRootNode;
    FParams: TStringList;
    FSession: TDbx4OdbcMetadataSession;
    FCategories: TDEItemsArray;
    FCommands: TDECommandsArray;
    FStreams: TDEComponentStreamArray;
    procedure BuildCategories;
    procedure ClearCategories;
  public
    constructor Create(ARootNode: TDbx4OdbcRootNode; const AConnectionName: string; AParams: TStrings);
    destructor Destroy; override;
    function IsConnected: Boolean;
    function ConnectSession(AShowError: Boolean = True): Boolean;
    procedure DisconnectSession;
    procedure RefreshCategories;
    function GetSettings: TDBX4OdbcConnSettings;
    procedure SaveSettings(const ASettings: TDBX4OdbcConnSettings);
    property ConnectionName: string read FConnectionName;
    property ConnectionParams: TStringList read FParams;
    property RootNode: TDbx4OdbcRootNode read FRootNode;
    property Session: TDbx4OdbcMetadataSession read FSession;
    function IsRoot: Boolean;
    function GetEnabled(AScopesArray: TScopesArray): Boolean;
    function GetEnabledValue: TDEValueRec;
    function GetNameValue: TDEValueRec;
    function GetIdentityValue: TDEValueRec;
    function GetCommandsArray: TDECommandsArray;
    function GetItemsArray: TDEItemsArray;
    function GetItemCount: Integer;
    function GetScopesArray: TScopesArray;
    function EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
    function GetImageIndex: Integer;
    function GetDisplayNameValue: TDEValueRec;
    function GetImageIndexValue: TDEValueRec;
    function GetObjectValue: TDEValueRec;
    function GetComponentStreamsArray: TDEComponentStreamArray;
  end;

  TDbx4OdbcConnectionStream = class(TInterfacedObject, IOTADataExplorerComponentStream)
  private
    FConnNode: TDbx4OdbcConnectionNode;
  public
    constructor Create(AConnNode: TDbx4OdbcConnectionNode);
    function GetFormat: Word;
    function GetStream(AItem: IOTADataExplorerItem; AScopes: TScopesArray; AStream: TStream): Boolean;
  end;

  TDbx4OdbcRootNode = class(TInterfacedObject,
    IOTADataExplorerItem,
    IOTADataExplorerRootItem,
    IOTADataExplorerStaticNodeItem)
  private
    FItems: TDEItemsArray;
    FCommands: TDECommandsArray;
    FConnectionsLoaded: Boolean;
    procedure EnsureLoaded;
  public
    constructor Create;
    procedure ReloadConnections;
    procedure AddNewConnection;
    procedure DeleteConnection(const AConnectionName: string);
    procedure CloseAllConnections;
    function IsRoot: Boolean;
    function GetEnabled(AScopesArray: TScopesArray): Boolean;
    function GetEnabledValue: TDEValueRec;
    function GetNameValue: TDEValueRec;
    function GetIdentityValue: TDEValueRec;
    function GetCommandsArray: TDECommandsArray;
    function GetItemsArray: TDEItemsArray;
    function GetItemCount: Integer;
    function GetScopesArray: TScopesArray;
    function EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
    function GetImageIndex: Integer;
    function GetDisplayNameValue: TDEValueRec;
    function GetImageIndexValue: TDEValueRec;
    function GetObjectValue: TDEValueRec;
    function GetComponentStreamsArray: TDEComponentStreamArray;
  end;

procedure Register;

implementation

const
  SRootNodeName = 'DBX4ODBC';
  SDefaultDbxConnectionsRel = 'Embarcadero\Studio\dbExpress\22.0\dbxconnections.ini';

var
  GRootNodeObj: TDbx4OdbcRootNode = nil;
  GRootNode: IOTADataExplorerItem = nil;
  GRegisterTimer: TTimer = nil;
  GRegisterRetries: Integer = 0;

type
  TRegisterRetryHelper = class
  public
    procedure OnTimer(Sender: TObject);
  end;

var
  GRegisterHelper: TRegisterRetryHelper = nil;

function TryRegisterRootNode: Boolean;
var
  LService: IOTADataExplorerService;
begin
  Result := GRootNode <> nil;
  if Result then
    Exit;
  if Supports(BorlandIDEServices, IOTADataExplorerService, LService) then
  begin
    GRootNodeObj := TDbx4OdbcRootNode.Create;
    GRootNode := GRootNodeObj;
    LService.RegisterRootNode(GRootNode);
    Result := True;
  end;
end;

procedure StopRegisterTimer;
begin
  FreeAndNil(GRegisterTimer);
  FreeAndNil(GRegisterHelper);
end;

procedure TRegisterRetryHelper.OnTimer(Sender: TObject);
begin
  Inc(GRegisterRetries);
  if TryRegisterRootNode or (GRegisterRetries >= 60) then
    StopRegisterTimer;
end;

function CategoryCaption(AKind: TDEObjectKind): string;
begin
  case AKind of
    okTables: Result := 'Tables';
    okViews: Result := 'Views';
    okSynonyms: Result := 'Synonyms';
    okProcedures: Result := 'Procedures';
  else
    Result := '';
  end;
end;

function CategoryImageIndex(AKind: TDEObjectKind): Integer;
begin
  case AKind of
    okTables: Result := piTables;
    okViews: Result := piViews;
    okSynonyms: Result := piSynonyms;
    okProcedures: Result := piStoredProc;
  else
    Result := piClosedFolder;
  end;
end;

function IsSupportedDriverName(const ADriverName: string): Boolean;
var
  LUpper: string;
begin
  LUpper := UpperCase(Trim(ADriverName));
  Result :=
    (LUpper = 'DBXOPENODBC') or
    (LUpper = 'OPENODBC') or
    LUpper.StartsWith('DBX4ODBC.');
end;

function GetDbxConnectionsIniPath: string;
var
  LOTAServices: IOTAServices;
  LReg: TRegistry;
  LDbxKey: string;
  LPublicDocs: array[0..MAX_PATH] of Char;
begin
  Result := '';

  if Supports(BorlandIDEServices, IOTAServices, LOTAServices) then
  begin
    LDbxKey := IncludeTrailingPathDelimiter(LOTAServices.GetBaseRegistryKey) + 'dbExpress';
    LReg := TRegistry.Create(KEY_READ);
    try
      LReg.RootKey := HKEY_CURRENT_USER;
      if LReg.OpenKeyReadOnly(LDbxKey) then
      begin
        if LReg.ValueExists('Connection Registry File') then
          Result := Trim(LReg.ReadString('Connection Registry File'));
        LReg.CloseKey;
      end;
    finally
      LReg.Free;
    end;
  end;

  if (Result = '') or (not FileExists(Result)) then
  begin
    if GetEnvironmentVariable('PUBLIC', LPublicDocs, MAX_PATH) > 0 then
      Result := IncludeTrailingPathDelimiter(string(LPublicDocs)) + 'Documents\' + SDefaultDbxConnectionsRel;
  end;
end;

function DefaultEvaluateValueRec(const AValueRec: TDEValueRec): TValue;
begin
  if AValueRec.ValueObj <> nil then
    Result := AValueRec.ValueObj
  else
    Result := AValueRec.Value;
end;

procedure NotifyRefreshNode(AIdentity: TObject; AItem: IOTADataExplorerItem; AChildren: Boolean);
var
  LService: IOTADataExplorerService;
begin
  if Supports(BorlandIDEServices, IOTADataExplorerService, LService) then
    LService.RefreshNode(AIdentity, AItem, AChildren);
end;

function MakeValidComponentName(const ARawName: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(ARawName) do
  begin
    C := ARawName[I];
    if CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Result := Result + C
    else
      Result := Result + '_';
  end;
  if Result = '' then
    Result := 'Dbx4OdbcConnection'
  else if CharInSet(Result[1], ['0'..'9']) then
    Result := 'Conn_' + Result;
end;

{ TDbx4OdbcConnectionStream }

constructor TDbx4OdbcConnectionStream.Create(AConnNode: TDbx4OdbcConnectionNode);
begin
  inherited Create;
  FConnNode := AConnNode;
end;

function TDbx4OdbcConnectionStream.GetFormat: Word;
begin
  Result := CF_COMPONENTS;
end;

function TDbx4OdbcConnectionStream.GetStream(AItem: IOTADataExplorerItem;
  AScopes: TScopesArray; AStream: TStream): Boolean;
var
  LConn: TSQLConnection;
  LDriverName, LDriverBpl, LKey, LVal: string;
  I: Integer;
  LTerm: TValueType;
begin
  Result := False;
  if (FConnNode = nil) or (AStream = nil) then
    Exit;

  LConn := TSQLConnection.Create(nil);
  try
    LConn.Name := MakeValidComponentName(FConnNode.ConnectionName) + 'Connection';
    LConn.ConnectionName := FConnNode.ConnectionName;
    LDriverName := Trim(FConnNode.ConnectionParams.Values['DriverName']);
    if LDriverName = '' then
      LDriverName := 'DbxOpenOdbc';
    LConn.DriverName := LDriverName;
    LConn.LoginPrompt := False;
    LConn.LoadParamsOnConnect := False;

    for I := 0 to FConnNode.ConnectionParams.Count - 1 do
    begin
      LKey := Trim(FConnNode.ConnectionParams.Names[I]);
      if LKey = '' then
        Continue;
      if SameText(LKey, TDBXPropertyNames.MetaDataPackageLoader) then
        Continue;
      LVal := FConnNode.ConnectionParams.ValueFromIndex[I];
      LConn.Params.Values[LKey] := LVal;
    end;

    LDriverBpl := ResolveDbx4OdbcDriverBplPath;
    if LDriverBpl <> '' then
    begin
      LConn.Params.Values[TDBXPropertyNames.DriverUnit] := 'DbxOpenOdbcDriver';
      LConn.Params.Values[TDBXPropertyNames.DriverPackageLoader] :=
        'TDBXOpenOdbcDriverLoaderNative,' + LDriverBpl;
    end;

    AStream.WriteComponent(LConn);
    { Delphi Form Designer 讀取 CF_COMPONENTS 時會迴圈讀到 vaNull 才結束 }
    LTerm := vaNull;
    AStream.Write(LTerm, SizeOf(LTerm));
    Result := True;
  finally
    LConn.Free;
  end;
end;

{ TDbx4OdbcCommand }

constructor TDbx4OdbcCommand.Create(AOwnerNode: TObject; AAction: TDECommandAction; const ACaption: string);
begin
  inherited Create;
  FOwnerNode := AOwnerNode;
  FAction := AAction;
  FCaption := ACaption;
end;

procedure TDbx4OdbcCommand.Execute(AItem: IOTADataExplorerItem; AScopes: TScopesArray);
var
  LRoot: TDbx4OdbcRootNode;
  LConn: TDbx4OdbcConnectionNode;
  LCat: TDbx4OdbcCategoryNode;
  LObj: TDbx4OdbcObjectNode;
  LSettings: TDBX4OdbcConnSettings;
begin
  case FAction of
    caRootAddConnection:
      begin
        LRoot := FOwnerNode as TDbx4OdbcRootNode;
        LRoot.AddNewConnection;
        NotifyRefreshNode(LRoot, LRoot, True);
      end;
    caRootRefresh:
      begin
        LRoot := FOwnerNode as TDbx4OdbcRootNode;
        LRoot.ReloadConnections;
        NotifyRefreshNode(LRoot, LRoot, True);
      end;
    caConnConnect:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        if LConn.ConnectSession(True) then
        begin
          if LConn.RootNode <> nil then
            NotifyRefreshNode(LConn.RootNode, LConn.RootNode, True)
          else
            NotifyRefreshNode(LConn, LConn, True);
        end;
      end;
    caConnDisconnect:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        LConn.DisconnectSession;
        if LConn.RootNode <> nil then
          NotifyRefreshNode(LConn.RootNode, LConn.RootNode, True)
        else
          NotifyRefreshNode(LConn, LConn, True);
      end;
    caConnEdit:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        LSettings := LConn.GetSettings;
        if ShowDbx4OdbcConnectionDialog('Edit Connection - ' + LConn.ConnectionName, False, LSettings) then
        begin
          LConn.DisconnectSession;
          LConn.SaveSettings(LSettings);
          if LConn.RootNode <> nil then
          begin
            LConn.RootNode.ReloadConnections;
            NotifyRefreshNode(LConn.RootNode, LConn.RootNode, True);
          end;
        end;
      end;
    caConnDelete:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        if MessageDlg(Format('Delete connection "%s"?', [LConn.ConnectionName]),
          mtConfirmation, [mbYes, mbNo], 0) = mrYes then
        begin
          LConn.DisconnectSession;
          LRoot := LConn.RootNode;
          if LRoot <> nil then
          begin
            LRoot.DeleteConnection(LConn.ConnectionName);
            NotifyRefreshNode(LRoot, LRoot, True);
          end;
        end;
      end;
    caConnRefresh:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        LConn.RefreshCategories;
        if LConn.RootNode <> nil then
          NotifyRefreshNode(LConn.RootNode, LConn.RootNode, True)
        else
          NotifyRefreshNode(LConn, LConn, True);
      end;
    caCatRefresh:
      begin
        LCat := FOwnerNode as TDbx4OdbcCategoryNode;
        LCat.Reload;
        NotifyRefreshNode(LCat, LCat, True);
      end;
    caObjView:
      begin
        LObj := FOwnerNode as TDbx4OdbcObjectNode;
        LObj.PreviewObjectData;
      end;
    caObjRefresh:
      begin
        LObj := FOwnerNode as TDbx4OdbcObjectNode;
        LObj.ReloadColumns;
        NotifyRefreshNode(LObj, LObj, True);
      end;
  end;
end;

procedure TDbx4OdbcCommand.Update(AItem: IOTADataExplorerItem; AScopes: TScopesArray);
begin
end;

function TDbx4OdbcCommand.GetCaption: string;
begin
  Result := FCaption;
end;

function TDbx4OdbcCommand.GetEnabled: Boolean;
var
  LConn: TDbx4OdbcConnectionNode;
begin
  case FAction of
    caConnConnect:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        Result := not LConn.IsConnected;
      end;
    caConnDisconnect:
      begin
        LConn := FOwnerNode as TDbx4OdbcConnectionNode;
        Result := LConn.IsConnected;
      end;
  else
    Result := True;
  end;
end;

function TDbx4OdbcCommand.GetVisible: Boolean;
begin
  Result := True;
end;

{ TDbx4OdbcColumnNode }

constructor TDbx4OdbcColumnNode.Create(const AInfo: TDEColumnInfo);
begin
  inherited Create;
  FInfo := AInfo;
end;

function TDbx4OdbcColumnNode.IsRoot: Boolean;
begin
  Result := False;
end;

function TDbx4OdbcColumnNode.GetEnabled(AScopesArray: TScopesArray): Boolean;
begin
  Result := True;
end;

function TDbx4OdbcColumnNode.GetEnabledValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('True');
end;

function TDbx4OdbcColumnNode.GetNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FInfo.ColumnName);
end;

function TDbx4OdbcColumnNode.GetDisplayNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FInfo.DisplayName);
end;

function TDbx4OdbcColumnNode.GetIdentityValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcColumnNode.GetCommandsArray: TDECommandsArray;
begin
  Result := nil;
end;

function TDbx4OdbcColumnNode.GetItemsArray: TDEItemsArray;
begin
  Result := nil;
end;

function TDbx4OdbcColumnNode.GetItemCount: Integer;
begin
  Result := 0;
end;

function TDbx4OdbcColumnNode.GetScopesArray: TScopesArray;
begin
  Result := nil;
end;

function TDbx4OdbcColumnNode.GetImageIndex: Integer;
begin
  Result := piFields;
end;

function TDbx4OdbcColumnNode.GetImageIndexValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('');
end;

function TDbx4OdbcColumnNode.GetObjectValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcColumnNode.GetComponentStreamsArray: TDEComponentStreamArray;
begin
  Result := nil;
end;

function TDbx4OdbcColumnNode.EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
begin
  Result := DefaultEvaluateValueRec(AValueRec);
end;

{ TDbx4OdbcObjectNode }

constructor TDbx4OdbcObjectNode.Create(AConnNode: TDbx4OdbcConnectionNode; AKind: TDEObjectKind; const AInfo: TDETableObjectInfo);
begin
  inherited Create;
  FConnNode := AConnNode;
  FKind := AKind;
  FInfo := AInfo;
  FLoaded := False;

  if FKind in [okTables, okViews] then
  begin
    SetLength(FCommands, 2);
    FCommands[0] := TDbx4OdbcCommand.Create(Self, caObjView, 'View');
    FCommands[1] := TDbx4OdbcCommand.Create(Self, caObjRefresh, 'Refresh');
  end;
end;

procedure TDbx4OdbcObjectNode.ReloadColumns;
begin
  FLoaded := False;
  FColumns := nil;
  EnsureColumnsLoaded;
end;

procedure TDbx4OdbcObjectNode.PreviewObjectData;
var
  LService: IOTADataExplorerService;
  LCaption, LSql: string;
  LParamsCopy: TStringList;
begin
  if (FConnNode = nil) or (not FConnNode.IsConnected) then
  begin
    MessageDlg('Connection is not active.', mtWarning, [mbOK], 0);
    Exit;
  end;

  if not Supports(BorlandIDEServices, IOTADataExplorerService, LService) then
  begin
    MessageDlg('IOTADataExplorerService is not available.', mtError, [mbOK], 0);
    Exit;
  end;

  LCaption := Format('%s: View %s', [FConnNode.ConnectionName, FInfo.DisplayName]);
  if LService.HasTab(LCaption) then
  begin
    LService.ActivateTab(LCaption);
    Exit;
  end;

  LSql := 'SELECT * FROM ' + FInfo.DisplayName;
  LParamsCopy := TStringList.Create;
  LParamsCopy.Assign(FConnNode.ConnectionParams);

  LService.AddTab(LCaption, TDbx4OdbcViewFrame,
    procedure(AFrame: TFrame)
    var
      LViewFrame: TDbx4OdbcViewFrame;
    begin
      try
        LViewFrame := AFrame as TDbx4OdbcViewFrame;
        LViewFrame.OpenQuery(LCaption, LParamsCopy, LSql);
      except
        on E: Exception do
          MessageDlg(Format('Failed to open view %s:'#13#10'%s', [FInfo.DisplayName, E.Message]),
            mtError, [mbOK], 0);
      end;
      LParamsCopy.Free;
    end);
end;

procedure TDbx4OdbcObjectNode.EnsureColumnsLoaded;
var
  LCols: TArray<TDEColumnInfo>;
  I: Integer;
begin
  if FLoaded then
    Exit;
  FLoaded := True;
  FColumns := nil;

  if not (FKind in [okTables, okViews]) then
    Exit;
  if (FConnNode = nil) or (not FConnNode.IsConnected) then
    Exit;

  try
    LCols := FConnNode.Session.GetColumns(FInfo);
    SetLength(FColumns, Length(LCols));
    for I := 0 to High(LCols) do
      FColumns[I] := TDbx4OdbcColumnNode.Create(LCols[I]);
  except
    on E: Exception do
      MessageDlg(Format('Failed to load columns for %s:'#13#10'%s', [FInfo.DisplayName, E.Message]),
        mtError, [mbOK], 0);
  end;
end;

function TDbx4OdbcObjectNode.IsRoot: Boolean;
begin
  Result := False;
end;

function TDbx4OdbcObjectNode.GetEnabled(AScopesArray: TScopesArray): Boolean;
begin
  Result := True;
end;

function TDbx4OdbcObjectNode.GetEnabledValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('True');
end;

function TDbx4OdbcObjectNode.GetNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FInfo.ObjectName);
end;

function TDbx4OdbcObjectNode.GetDisplayNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FInfo.DisplayName);
end;

function TDbx4OdbcObjectNode.GetIdentityValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcObjectNode.GetCommandsArray: TDECommandsArray;
begin
  Result := FCommands;
end;

function TDbx4OdbcObjectNode.GetItemsArray: TDEItemsArray;
begin
  if FKind in [okTables, okViews] then
    EnsureColumnsLoaded;
  Result := FColumns;
end;

function TDbx4OdbcObjectNode.GetItemCount: Integer;
begin
  if FKind in [okTables, okViews] then
  begin
    if not FLoaded then
      Exit(1); { 允許使用者點擊展開時觸發延遲讀取 }
    Exit(Length(FColumns));
  end;
  Result := 0;
end;

function TDbx4OdbcObjectNode.GetScopesArray: TScopesArray;
begin
  Result := nil;
end;

function TDbx4OdbcObjectNode.GetImageIndex: Integer;
begin
  Result := CategoryImageIndex(FKind);
end;

function TDbx4OdbcObjectNode.GetImageIndexValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('');
end;

function TDbx4OdbcObjectNode.GetObjectValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcObjectNode.GetComponentStreamsArray: TDEComponentStreamArray;
begin
  Result := nil;
end;

function TDbx4OdbcObjectNode.EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
begin
  Result := DefaultEvaluateValueRec(AValueRec);
end;

{ TDbx4OdbcCategoryNode }

constructor TDbx4OdbcCategoryNode.Create(AConnNode: TDbx4OdbcConnectionNode; AKind: TDEObjectKind);
begin
  inherited Create;
  FConnNode := AConnNode;
  FKind := AKind;
  FCaption := CategoryCaption(AKind);
  FLoaded := False;
  SetLength(FCommands, 1);
  FCommands[0] := TDbx4OdbcCommand.Create(Self, caCatRefresh, 'Refresh');
end;

procedure TDbx4OdbcCategoryNode.EnsureLoaded;
begin
  if not FLoaded then
    Reload;
end;

procedure TDbx4OdbcCategoryNode.Reload;
var
  LObjs: TArray<TDETableObjectInfo>;
  I: Integer;
begin
  FLoaded := True;
  FItems := nil;

  if (FConnNode = nil) or (not FConnNode.IsConnected) then
    Exit;

  try
    LObjs := FConnNode.Session.GetObjects(FKind);
    SetLength(FItems, Length(LObjs));
    for I := 0 to High(LObjs) do
      FItems[I] := TDbx4OdbcObjectNode.Create(FConnNode, FKind, LObjs[I]);
  except
    on E: Exception do
      MessageDlg(Format('Failed to load %s:'#13#10'%s', [FCaption, E.Message]),
        mtError, [mbOK], 0);
  end;
end;

function TDbx4OdbcCategoryNode.IsRoot: Boolean;
begin
  Result := False;
end;

function TDbx4OdbcCategoryNode.GetEnabled(AScopesArray: TScopesArray): Boolean;
begin
  Result := True;
end;

function TDbx4OdbcCategoryNode.GetEnabledValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('True');
end;

function TDbx4OdbcCategoryNode.GetNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FCaption);
end;

function TDbx4OdbcCategoryNode.GetDisplayNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FCaption);
end;

function TDbx4OdbcCategoryNode.GetIdentityValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcCategoryNode.GetCommandsArray: TDECommandsArray;
begin
  Result := FCommands;
end;

function TDbx4OdbcCategoryNode.GetItemsArray: TDEItemsArray;
begin
  EnsureLoaded;
  Result := FItems;
end;

function TDbx4OdbcCategoryNode.GetItemCount: Integer;
begin
  if not FLoaded then
    Exit(1); { 允許點擊展開才查詢資料庫 }
  Result := Length(FItems);
end;

function TDbx4OdbcCategoryNode.GetScopesArray: TScopesArray;
begin
  Result := nil;
end;

function TDbx4OdbcCategoryNode.GetImageIndex: Integer;
begin
  Result := CategoryImageIndex(FKind);
end;

function TDbx4OdbcCategoryNode.GetImageIndexValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('');
end;

function TDbx4OdbcCategoryNode.GetObjectValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcCategoryNode.GetComponentStreamsArray: TDEComponentStreamArray;
begin
  Result := nil;
end;

function TDbx4OdbcCategoryNode.EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
begin
  Result := DefaultEvaluateValueRec(AValueRec);
end;

{ TDbx4OdbcConnectionNode }

constructor TDbx4OdbcConnectionNode.Create(ARootNode: TDbx4OdbcRootNode; const AConnectionName: string; AParams: TStrings);
begin
  inherited Create;
  FRootNode := ARootNode;
  FConnectionName := AConnectionName;
  FParams := TStringList.Create;
  if AParams <> nil then
    FParams.Assign(AParams);
  FSession := TDbx4OdbcMetadataSession.Create;

  SetLength(FCommands, 5);
  FCommands[0] := TDbx4OdbcCommand.Create(Self, caConnConnect, 'Connect');
  FCommands[1] := TDbx4OdbcCommand.Create(Self, caConnDisconnect, 'Disconnect');
  FCommands[2] := TDbx4OdbcCommand.Create(Self, caConnEdit, 'Edit Connection...');
  FCommands[3] := TDbx4OdbcCommand.Create(Self, caConnDelete, 'Delete Connection');
  FCommands[4] := TDbx4OdbcCommand.Create(Self, caConnRefresh, 'Refresh');

  SetLength(FStreams, 1);
  FStreams[0] := TDbx4OdbcConnectionStream.Create(Self);
end;

function TDbx4OdbcConnectionNode.GetSettings: TDBX4OdbcConnSettings;
begin
  Result.ConnectionName := FConnectionName;
  Result.DriverName := FParams.Values['DriverName'];
  Result.ConnectionString := FParams.Values['ConnectionString'];
  Result.Database := FParams.Values['Database'];
  Result.UserName := FParams.Values['User_Name'];
  Result.Password := FParams.Values['Password'];
end;

procedure TDbx4OdbcConnectionNode.SaveSettings(const ASettings: TDBX4OdbcConnSettings);
var
  LIniPath: string;
  LIni: TMemIniFile;
begin
  LIniPath := GetDbxConnectionsIniPath;
  if LIniPath = '' then
    Exit;

  LIni := TMemIniFile.Create(LIniPath);
  try
    LIni.WriteString(FConnectionName, 'DriverName', ASettings.DriverName);
    LIni.WriteString(FConnectionName, 'ConnectionString', ASettings.ConnectionString);
    LIni.WriteString(FConnectionName, 'Database', ASettings.Database);
    LIni.WriteString(FConnectionName, 'User_Name', ASettings.UserName);
    LIni.WriteString(FConnectionName, 'Password', ASettings.Password);
    LIni.UpdateFile;
  finally
    LIni.Free;
  end;
end;

destructor TDbx4OdbcConnectionNode.Destroy;
begin
  DisconnectSession;
  FreeAndNil(FSession);
  FreeAndNil(FParams);
  inherited;
end;

procedure TDbx4OdbcConnectionNode.BuildCategories;
begin
  SetLength(FCategories, 4);
  FCategories[0] := TDbx4OdbcCategoryNode.Create(Self, okTables);
  FCategories[1] := TDbx4OdbcCategoryNode.Create(Self, okViews);
  FCategories[2] := TDbx4OdbcCategoryNode.Create(Self, okSynonyms);
  FCategories[3] := TDbx4OdbcCategoryNode.Create(Self, okProcedures);
end;

procedure TDbx4OdbcConnectionNode.ClearCategories;
begin
  FCategories := nil;
end;

function TDbx4OdbcConnectionNode.IsConnected: Boolean;
begin
  Result := (FSession <> nil) and FSession.IsConnected;
end;

function TDbx4OdbcConnectionNode.ConnectSession(AShowError: Boolean): Boolean;
begin
  if IsConnected then
    Exit(True);

  Result := False;
  try
    FSession.Open(FParams);
    BuildCategories;
    Result := True;
  except
    on E: Exception do
    begin
      FSession.Close;
      ClearCategories;
      if AShowError then
        MessageDlg(Format('Failed to connect "%s":'#13#10'%s', [FConnectionName, E.Message]),
          mtError, [mbOK], 0);
    end;
  end;
end;

procedure TDbx4OdbcConnectionNode.DisconnectSession;
begin
  if FSession <> nil then
    FSession.Close;
  ClearCategories;
end;

procedure TDbx4OdbcConnectionNode.RefreshCategories;
begin
  if not IsConnected then
  begin
    ConnectSession(True);
    Exit;
  end;
  BuildCategories;
end;

function TDbx4OdbcConnectionNode.IsRoot: Boolean;
begin
  Result := False;
end;

function TDbx4OdbcConnectionNode.GetEnabled(AScopesArray: TScopesArray): Boolean;
begin
  Result := True;
end;

function TDbx4OdbcConnectionNode.GetEnabledValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('True');
end;

function TDbx4OdbcConnectionNode.GetNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FConnectionName);
end;

function TDbx4OdbcConnectionNode.GetDisplayNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(FConnectionName);
end;

function TDbx4OdbcConnectionNode.GetIdentityValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcConnectionNode.GetCommandsArray: TDECommandsArray;
begin
  Result := FCommands;
end;

function TDbx4OdbcConnectionNode.GetItemsArray: TDEItemsArray;
begin
  if not IsConnected then
    ConnectSession(True);
  Result := FCategories;
end;

function TDbx4OdbcConnectionNode.GetItemCount: Integer;
begin
  if IsConnected then
    Result := Length(FCategories)
  else
    Result := 0;
end;

function TDbx4OdbcConnectionNode.GetScopesArray: TScopesArray;
begin
  Result := nil;
end;

function TDbx4OdbcConnectionNode.GetImageIndex: Integer;
begin
  if IsConnected then
    Result := piConnection
  else
    Result := piNoConnection;
end;

function TDbx4OdbcConnectionNode.GetImageIndexValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('');
end;

function TDbx4OdbcConnectionNode.GetObjectValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcConnectionNode.GetComponentStreamsArray: TDEComponentStreamArray;
begin
  Result := FStreams;
end;

function TDbx4OdbcConnectionNode.EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
begin
  Result := DefaultEvaluateValueRec(AValueRec);
end;

{ TDbx4OdbcRootNode }

constructor TDbx4OdbcRootNode.Create;
begin
  inherited Create;
  FConnectionsLoaded := False;
  SetLength(FCommands, 2);
  FCommands[0] := TDbx4OdbcCommand.Create(Self, caRootAddConnection, 'Add New Connection...');
  FCommands[1] := TDbx4OdbcCommand.Create(Self, caRootRefresh, 'Refresh');
end;

procedure TDbx4OdbcRootNode.AddNewConnection;
var
  LSettings: TDBX4OdbcConnSettings;
  LIniPath: string;
  LIni: TMemIniFile;
begin
  LSettings.ConnectionName := '';
  LSettings.DriverName := 'DbxOpenOdbc';
  LSettings.ConnectionString := '';
  LSettings.Database := '';
  LSettings.UserName := '';
  LSettings.Password := '';

  if not ShowDbx4OdbcConnectionDialog('Add New Connection', True, LSettings) then
    Exit;

  LIniPath := GetDbxConnectionsIniPath;
  if LIniPath = '' then
  begin
    MessageDlg('Cannot determine dbxconnections.ini path.', mtError, [mbOK], 0);
    Exit;
  end;

  LIni := TMemIniFile.Create(LIniPath);
  try
    if LIni.SectionExists(LSettings.ConnectionName) then
    begin
      if MessageDlg(Format('Connection "%s" already exists. Overwrite?', [LSettings.ConnectionName]),
        mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
        Exit;
    end;
    LIni.WriteString(LSettings.ConnectionName, 'DriverName', LSettings.DriverName);
    LIni.WriteString(LSettings.ConnectionName, 'ConnectionString', LSettings.ConnectionString);
    LIni.WriteString(LSettings.ConnectionName, 'Database', LSettings.Database);
    LIni.WriteString(LSettings.ConnectionName, 'User_Name', LSettings.UserName);
    LIni.WriteString(LSettings.ConnectionName, 'Password', LSettings.Password);
    LIni.UpdateFile;
  finally
    LIni.Free;
  end;

  ReloadConnections;
end;

procedure TDbx4OdbcRootNode.DeleteConnection(const AConnectionName: string);
var
  LIniPath: string;
  LIni: TMemIniFile;
begin
  LIniPath := GetDbxConnectionsIniPath;
  if LIniPath = '' then
    Exit;

  LIni := TMemIniFile.Create(LIniPath);
  try
    LIni.EraseSection(AConnectionName);
    LIni.UpdateFile;
  finally
    LIni.Free;
  end;

  ReloadConnections;
end;

procedure TDbx4OdbcRootNode.EnsureLoaded;
begin
  if not FConnectionsLoaded then
    ReloadConnections;
end;

procedure TDbx4OdbcRootNode.CloseAllConnections;
var
  I: Integer;
  LObj: TObject;
begin
  for I := 0 to High(FItems) do
  begin
    LObj := FItems[I].IdentityValue.ValueObj;
    if LObj is TDbx4OdbcConnectionNode then
      TDbx4OdbcConnectionNode(LObj).DisconnectSession;
  end;
end;

procedure TDbx4OdbcRootNode.ReloadConnections;
var
  LIniPath: string;
  LIni: TMemIniFile;
  LSections, LParams: TStringList;
  I, LCount: Integer;
  LSection, LDriverName: string;
begin
  CloseAllConnections;
  FConnectionsLoaded := True;
  FItems := nil;

  LIniPath := GetDbxConnectionsIniPath;
  if (LIniPath = '') or (not FileExists(LIniPath)) then
    Exit;

  LIni := TMemIniFile.Create(LIniPath);
  LSections := TStringList.Create;
  LParams := TStringList.Create;
  try
    LIni.ReadSections(LSections);
    LSections.Sort;
    LCount := 0;
    SetLength(FItems, LSections.Count);
    for I := 0 to LSections.Count - 1 do
    begin
      LSection := Trim(LSections[I]);
      if LSection = '' then
        Continue;
      LDriverName := LIni.ReadString(LSection, 'DriverName', '');
      if IsSupportedDriverName(LDriverName) then
      begin
        LParams.Clear;
        LIni.ReadSectionValues(LSection, LParams);
        FItems[LCount] := TDbx4OdbcConnectionNode.Create(Self, LSection, LParams);
        Inc(LCount);
      end;
    end;
    SetLength(FItems, LCount);
  finally
    LParams.Free;
    LSections.Free;
    LIni.Free;
  end;
end;

function TDbx4OdbcRootNode.IsRoot: Boolean;
begin
  Result := True;
end;

function TDbx4OdbcRootNode.GetEnabled(AScopesArray: TScopesArray): Boolean;
begin
  Result := True;
end;

function TDbx4OdbcRootNode.GetEnabledValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('True');
end;

function TDbx4OdbcRootNode.GetNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(SRootNodeName);
end;

function TDbx4OdbcRootNode.GetDisplayNameValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(SRootNodeName);
end;

function TDbx4OdbcRootNode.GetIdentityValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcRootNode.GetCommandsArray: TDECommandsArray;
begin
  Result := FCommands;
end;

function TDbx4OdbcRootNode.GetItemsArray: TDEItemsArray;
begin
  EnsureLoaded;
  Result := FItems;
end;

function TDbx4OdbcRootNode.GetItemCount: Integer;
begin
  EnsureLoaded;
  Result := Length(FItems);
end;

function TDbx4OdbcRootNode.GetScopesArray: TScopesArray;
begin
  Result := nil;
end;

function TDbx4OdbcRootNode.GetImageIndex: Integer;
begin
  Result := piDatabase;
end;

function TDbx4OdbcRootNode.GetImageIndexValue: TDEValueRec;
begin
  Result := TDEValueRec.Create('');
end;

function TDbx4OdbcRootNode.GetObjectValue: TDEValueRec;
begin
  Result := TDEValueRec.Create(Self);
end;

function TDbx4OdbcRootNode.GetComponentStreamsArray: TDEComponentStreamArray;
begin
  Result := nil;
end;

function TDbx4OdbcRootNode.EvaluateValueRec(const AValueRec: TDEValueRec; AScopes: TScopesArray): TValue;
begin
  Result := DefaultEvaluateValueRec(AValueRec);
end;

procedure Register;
begin
  if not TryRegisterRootNode then
  begin
    { 若 IDE 啟動時 DataExplorerService 尚未就緒，延遲重試直到註冊完成 }
    if GRegisterTimer = nil then
    begin
      GRegisterRetries := 0;
      GRegisterHelper := TRegisterRetryHelper.Create;
      GRegisterTimer := TTimer.Create(nil);
      GRegisterTimer.Interval := 500;
      GRegisterTimer.OnTimer := GRegisterHelper.OnTimer;
      GRegisterTimer.Enabled := True;
    end;
  end;
end;

initialization

finalization
var
  LService: IOTADataExplorerService;
begin
  StopRegisterTimer;
  if GRootNodeObj <> nil then
    GRootNodeObj.CloseAllConnections;
  if (GRootNode <> nil) and Supports(BorlandIDEServices, IOTADataExplorerService, LService) then
    LService.UnregisterRootNode(GRootNode);
  GRootNode := nil;
  GRootNodeObj := nil;
end;

end.
