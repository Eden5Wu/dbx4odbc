unit DbxOpenOdbcViewFrame;

{
  DBX4ODBC IDE 內嵌資料檢視／編輯分頁（TFrame）
  透過 IOTADataExplorerService.AddTab 掛載於 Delphi IDE 編輯器分頁列。
  採用 DBX4 標準可編輯鏈路：
  TSQLConnection -> TSQLDataSet -> TDataSetProvider -> TClientDataSet (PacketRecords=100)
  -> TDataSource -> TDBGrid + TDBNavigator
}

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.DBGrids,
  Vcl.DBCtrls,
  Vcl.Dialogs,
  Data.DB,
  Data.DBXCommon,
  Data.SqlExpr,
  Datasnap.Provider,
  Datasnap.DBClient,
  DesignIntf,
  DataExplorerAPI,
  DbxOpenOdbcExplorerMetadata;

type
  TDbx4OdbcViewFrame = class(TFrame, IDataExplorerFrame)
  private
    FTabCaption: string;
    FEdtSql: TEdit;
    FBtnApply: TButton;
    FBtnCancelUpdates: TButton;
    FGrid: TDBGrid;
    FNavigator: TDBNavigator;
    FLblStatus: TLabel;
    FConnection: TSQLConnection;
    FSqlDataSet: TSQLDataSet;
    FProvider: TDataSetProvider;
    FClientDataSet: TClientDataSet;
    FDataSource: TDataSource;
    FLastReconcileError: string;
    procedure BuildUI;
    procedure BuildDataPipeline;
    procedure UpdateStatus;
    procedure ExecuteCurrentSql;
    procedure OnEdtSqlKeyPress(Sender: TObject; var Key: Char);
    procedure OnBtnApplyClick(Sender: TObject);
    procedure OnBtnCancelUpdatesClick(Sender: TObject);
    procedure OnDataSetAfterPostOrDelete(DataSet: TDataSet);
    procedure OnClientReconcileError(DataSet: TCustomClientDataSet; E: EReconcileError;
      UpdateKind: TUpdateKind; var Action: TReconcileAction);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenQuery(const ATabCaption: string; AParams: TStrings; const ASql: string);
    { IDataExplorerFrame }
    function GetEditState: TEditState;
    function EditAction(Action: TEditAction): Boolean;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPI;

const
  SDefaultPacketRecords = 100;

{ TDbx4OdbcViewFrame }

constructor TDbx4OdbcViewFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BuildDataPipeline;
  BuildUI;
end;

destructor TDbx4OdbcViewFrame.Destroy;
begin
  try
    if FClientDataSet <> nil then
      FClientDataSet.Close;
    if FSqlDataSet <> nil then
      FSqlDataSet.Close;
    if FConnection <> nil then
      FConnection.Connected := False;
  except
  end;
  inherited Destroy;
end;

procedure TDbx4OdbcViewFrame.BuildDataPipeline;
begin
  FConnection := TSQLConnection.Create(Self);
  FConnection.LoginPrompt := False;
  FConnection.KeepConnection := True;

  FSqlDataSet := TSQLDataSet.Create(Self);
  FSqlDataSet.SQLConnection := FConnection;
  FSqlDataSet.CommandType := ctQuery;

  FProvider := TDataSetProvider.Create(Self);
  FProvider.DataSet := FSqlDataSet;
  FProvider.ResolveToDataSet := False;
  FProvider.UpdateMode := upWhereKeyOnly;
  FProvider.Options := [poAllowCommandText, poUseQuoteChar];

  FClientDataSet := TClientDataSet.Create(Self);
  FClientDataSet.SetProvider(FProvider);
  FClientDataSet.PacketRecords := SDefaultPacketRecords;
  FClientDataSet.AfterPost := OnDataSetAfterPostOrDelete;
  FClientDataSet.AfterDelete := OnDataSetAfterPostOrDelete;
  FClientDataSet.OnReconcileError := OnClientReconcileError;

  FDataSource := TDataSource.Create(Self);
  FDataSource.DataSet := FClientDataSet;
end;

procedure TDbx4OdbcViewFrame.BuildUI;
var
  LPnlTop, LPnlBottom: TPanel;
begin
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  { 頂部 SQL 列（按 Enter 直接執行） }
  LPnlTop := TPanel.Create(Self);
  LPnlTop.Parent := Self;
  LPnlTop.Align := alTop;
  LPnlTop.Height := 34;
  LPnlTop.BevelOuter := bvNone;

  FEdtSql := TEdit.Create(Self);
  FEdtSql.Parent := LPnlTop;
  FEdtSql.Align := alClient;
  FEdtSql.AlignWithMargins := True;
  FEdtSql.Margins.Left := 6;
  FEdtSql.Margins.Right := 6;
  FEdtSql.Margins.Top := 6;
  FEdtSql.Margins.Bottom := 5;
  FEdtSql.TextHint := 'Press Enter to execute SQL...';
  FEdtSql.OnKeyPress := OnEdtSqlKeyPress;

  { 底部 Navigator 與 ApplyUpdates 按鈕 }
  LPnlBottom := TPanel.Create(Self);
  LPnlBottom.Parent := Self;
  LPnlBottom.Align := alBottom;
  LPnlBottom.Height := 34;
  LPnlBottom.BevelOuter := bvNone;

  FNavigator := TDBNavigator.Create(Self);
  FNavigator.Parent := LPnlBottom;
  FNavigator.Left := 6;
  FNavigator.Top := 5;
  FNavigator.Height := 24;
  FNavigator.Width := 230;
  FNavigator.Flat := True;
  FNavigator.DataSource := FDataSource;
  FNavigator.VisibleButtons := [
    nbFirst, nbPrior, nbNext, nbLast,
    nbInsert, nbDelete, nbPost, nbCancel, nbRefresh
  ];

  FBtnApply := TButton.Create(Self);
  FBtnApply.Parent := LPnlBottom;
  FBtnApply.Caption := 'Apply Updates';
  FBtnApply.Width := 96;
  FBtnApply.Height := 24;
  FBtnApply.Left := 244;
  FBtnApply.Top := 5;
  FBtnApply.OnClick := OnBtnApplyClick;

  FBtnCancelUpdates := TButton.Create(Self);
  FBtnCancelUpdates.Parent := LPnlBottom;
  FBtnCancelUpdates.Caption := 'Revert All';
  FBtnCancelUpdates.Width := 78;
  FBtnCancelUpdates.Height := 24;
  FBtnCancelUpdates.Left := 346;
  FBtnCancelUpdates.Top := 5;
  FBtnCancelUpdates.OnClick := OnBtnCancelUpdatesClick;

  FLblStatus := TLabel.Create(Self);
  FLblStatus.Parent := LPnlBottom;
  FLblStatus.Left := 436;
  FLblStatus.Top := 10;
  FLblStatus.Caption := 'PacketRecords: 100';

  { 中央可編輯資料格 }
  FGrid := TDBGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.Align := alClient;
  FGrid.DataSource := FDataSource;
  FGrid.Options := [
    dgEditing, dgTitles, dgIndicator, dgColumnResize,
    dgColLines, dgRowLines, dgTabs, dgConfirmDelete,
    dgCancelOnExit, dgTitleClick
  ];
end;

procedure TDbx4OdbcViewFrame.OpenQuery(const ATabCaption: string; AParams: TStrings; const ASql: string);
var
  LDriverBpl: string;
  I: Integer;
  LKey, LVal: string;
begin
  FTabCaption := ATabCaption;
  FEdtSql.Text := ASql;

  LDriverBpl := ResolveDbx4OdbcDriverBplPath;
  if LDriverBpl = '' then
    raise Exception.Create('DbxOpenOdbcDataExplorer280.bpl not found.');

  FClientDataSet.Close;
  FSqlDataSet.Close;
  FConnection.Connected := False;
  FConnection.LoadParamsOnConnect := False;
  FConnection.DriverName := 'DBX4ODBC';
  FConnection.ConnectionName := '';
  FConnection.Params.Clear;

  if AParams <> nil then
  begin
    for I := 0 to AParams.Count - 1 do
    begin
      LKey := Trim(AParams.Names[I]);
      if LKey = '' then
        Continue;
      { 嚴禁傳入 MetaDataPackageLoader，並略過 DriverName / ConnectionName / DriverPackageLoader }
      if SameText(LKey, TDBXPropertyNames.MetaDataPackageLoader) or
         SameText(LKey, TDBXPropertyNames.DriverName) or
         SameText(LKey, TDBXPropertyNames.ConnectionName) or
         SameText(LKey, TDBXPropertyNames.DriverPackageLoader) then
        Continue;
      LVal := AParams.ValueFromIndex[I];
      FConnection.Params.Values[LKey] := LVal;
    end;
  end;

  FConnection.Params.Values[TDBXPropertyNames.DriverUnit] := 'DbxOpenOdbcDriver';
  FConnection.Params.Values[TDBXPropertyNames.DriverPackageLoader] :=
    'TDBXOpenOdbcDriverLoaderNative,' + LDriverBpl;

  FConnection.Connected := True;
  FSqlDataSet.CommandText := ASql;
  FClientDataSet.SetProvider(FProvider);
  FClientDataSet.PacketRecords := SDefaultPacketRecords;
  FClientDataSet.Open;
  UpdateStatus;
end;

procedure TDbx4OdbcViewFrame.UpdateStatus;
var
  LChanges: Integer;
begin
  if (FClientDataSet <> nil) and FClientDataSet.Active then
  begin
    LChanges := FClientDataSet.ChangeCount;
    FLblStatus.Caption := Format('PacketRecords: %d | Pending changes: %d',
      [FClientDataSet.PacketRecords, LChanges]);
    FBtnApply.Enabled := LChanges > 0;
    FBtnCancelUpdates.Enabled := LChanges > 0;
  end
  else
  begin
    FLblStatus.Caption := Format('PacketRecords: %d', [SDefaultPacketRecords]);
    FBtnApply.Enabled := False;
    FBtnCancelUpdates.Enabled := False;
  end;
end;

procedure TDbx4OdbcViewFrame.OnDataSetAfterPostOrDelete(DataSet: TDataSet);
begin
  UpdateStatus;
end;

procedure TDbx4OdbcViewFrame.OnClientReconcileError(DataSet: TCustomClientDataSet;
  E: EReconcileError; UpdateKind: TUpdateKind; var Action: TReconcileAction);
begin
  FLastReconcileError := E.Message;
  Action := raAbort;
end;

procedure TDbx4OdbcViewFrame.ExecuteCurrentSql;
begin
  if Trim(FEdtSql.Text) = '' then
    Exit;
  try
    FClientDataSet.Close;
    FSqlDataSet.Close;
    FSqlDataSet.CommandText := FEdtSql.Text;
    { Close 會清除 SetProvider 設定的 AppServer，重新 Open 前必須再次綁定 }
    FClientDataSet.SetProvider(FProvider);
    FClientDataSet.PacketRecords := SDefaultPacketRecords;
    FClientDataSet.Open;
    UpdateStatus;
  except
    on E: Exception do
      MessageDlg(Format('Query failed:'#13#10'%s', [E.Message]), mtError, [mbOK], 0);
  end;
end;

procedure TDbx4OdbcViewFrame.OnEdtSqlKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0; { 避免單行 TEdit 發出系統提示音 }
    ExecuteCurrentSql;
  end;
end;

procedure TDbx4OdbcViewFrame.OnBtnApplyClick(Sender: TObject);
var
  LErrors: Integer;
begin
  if not FClientDataSet.Active then
    Exit;
  try
    if FClientDataSet.State in [dsEdit, dsInsert] then
      FClientDataSet.Post;
    FLastReconcileError := '';
    LErrors := FClientDataSet.ApplyUpdates(0);
    UpdateStatus;
    if LErrors > 0 then
    begin
      if FLastReconcileError <> '' then
        MessageDlg(Format('ApplyUpdates failed (%d error(s)):'#13#10'%s',
          [LErrors, FLastReconcileError]), mtError, [mbOK], 0)
      else
        MessageDlg(Format('ApplyUpdates failed with %d error(s).', [LErrors]), mtError, [mbOK], 0);
    end;
  except
    on E: Exception do
      MessageDlg(Format('ApplyUpdates exception:'#13#10'%s', [E.Message]), mtError, [mbOK], 0);
  end;
end;

procedure TDbx4OdbcViewFrame.OnBtnCancelUpdatesClick(Sender: TObject);
begin
  if FClientDataSet.Active then
  begin
    FClientDataSet.CancelUpdates;
    UpdateStatus;
  end;
end;

function TDbx4OdbcViewFrame.GetEditState: TEditState;
begin
  Result := [];
end;

function TDbx4OdbcViewFrame.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

end.
