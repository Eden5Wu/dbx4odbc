unit DbxOpenOdbcConnDialog;

{
  DBX4ODBC 連線新增／編輯對話框（純程式建立 VCL 表單，不依賴 .dfm）
}

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Dialogs;

type
  TDBX4OdbcConnSettings = record
    ConnectionName: string;
    DriverName: string;
    ConnectionString: string;
    Database: string;
    UserName: string;
    Password: string;
  end;

function ShowDbx4OdbcConnectionDialog(
  const ATitle: string;
  AAllowRename: Boolean;
  var ASettings: TDBX4OdbcConnSettings): Boolean;

implementation

type
  TConnEditorForm = class(TForm)
  private
    FEdtName: TEdit;
    FCboDriver: TComboBox;
    FEdtConnStr: TEdit;
    FEdtDatabase: TEdit;
    FEdtUser: TEdit;
    FEdtPassword: TEdit;
    FBtnOk: TButton;
    FBtnCancel: TButton;
    procedure BtnOkClick(Sender: TObject);
  public
    constructor CreateDialog(const ATitle: string; AAllowRename: Boolean; const ASettings: TDBX4OdbcConnSettings);
    function GetSettings: TDBX4OdbcConnSettings;
  end;

constructor TConnEditorForm.CreateDialog(const ATitle: string; AAllowRename: Boolean; const ASettings: TDBX4OdbcConnSettings);
var
  LLbl: TLabel;
  LY: Integer;
  LPnlButtons: TPanel;

  function AddRow(const ACaption: string; var AY: Integer): TEdit;
  begin
    LLbl := TLabel.Create(Self);
    LLbl.Parent := Self;
    LLbl.Left := 16;
    LLbl.Top := AY + 3;
    LLbl.Caption := ACaption;

    Result := TEdit.Create(Self);
    Result.Parent := Self;
    Result.Left := 136;
    Result.Top := AY;
    Result.Width := 348;
    Result.Anchors := [akLeft, akTop, akRight];
    Inc(AY, 32);
  end;

begin
  inherited CreateNew(nil);
  Caption := ATitle;
  BorderStyle := bsDialog;
  Position := poScreenCenter;
  ClientWidth := 504;
  ClientHeight := 252;
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  LY := 16;

  FEdtName := AddRow('Connection Name:', LY);
  FEdtName.Text := ASettings.ConnectionName;
  FEdtName.ReadOnly := not AAllowRename;
  if not AAllowRename then
    FEdtName.Color := $00F0F0F0;

  LLbl := TLabel.Create(Self);
  LLbl.Parent := Self;
  LLbl.Left := 16;
  LLbl.Top := LY + 3;
  LLbl.Caption := 'Driver Name:';

  FCboDriver := TComboBox.Create(Self);
  FCboDriver.Parent := Self;
  FCboDriver.Left := 136;
  FCboDriver.Top := LY;
  FCboDriver.Width := 348;
  FCboDriver.Style := csDropDown;
  FCboDriver.Items.Add('DbxOpenOdbc');
  FCboDriver.Items.Add('OpenOdbc');
  if Trim(ASettings.DriverName) <> '' then
    FCboDriver.Text := ASettings.DriverName
  else
    FCboDriver.Text := 'DbxOpenOdbc';
  Inc(LY, 32);

  FEdtConnStr := AddRow('ConnectionString:', LY);
  FEdtConnStr.Text := ASettings.ConnectionString;
  if ASettings.ConnectionString = '' then
    FEdtConnStr.TextHint := 'DRIVER={ODBC Driver 17 for SQL Server};Server=127.0.0.1;Database=master;Trusted_Connection=yes;';

  FEdtDatabase := AddRow('Database:', LY);
  FEdtDatabase.Text := ASettings.Database;

  FEdtUser := AddRow('User Name:', LY);
  FEdtUser.Text := ASettings.UserName;

  FEdtPassword := AddRow('Password:', LY);
  FEdtPassword.PasswordChar := '*';
  FEdtPassword.Text := ASettings.Password;

  LPnlButtons := TPanel.Create(Self);
  LPnlButtons.Parent := Self;
  LPnlButtons.Align := alBottom;
  LPnlButtons.Height := 44;
  LPnlButtons.BevelOuter := bvNone;

  FBtnOk := TButton.Create(Self);
  FBtnOk.Parent := LPnlButtons;
  FBtnOk.Caption := 'OK';
  FBtnOk.Default := True;
  FBtnOk.Width := 88;
  FBtnOk.Height := 26;
  FBtnOk.Left := ClientWidth - 196;
  FBtnOk.Top := 9;
  FBtnOk.OnClick := BtnOkClick;

  FBtnCancel := TButton.Create(Self);
  FBtnCancel.Parent := LPnlButtons;
  FBtnCancel.Caption := 'Cancel';
  FBtnCancel.Cancel := True;
  FBtnCancel.ModalResult := mrCancel;
  FBtnCancel.Width := 88;
  FBtnCancel.Height := 26;
  FBtnCancel.Left := ClientWidth - 100;
  FBtnCancel.Top := 9;
end;

procedure TConnEditorForm.BtnOkClick(Sender: TObject);
begin
  if Trim(FEdtName.Text) = '' then
  begin
    MessageDlg('Please enter a Connection Name.', mtWarning, [mbOK], 0);
    FEdtName.SetFocus;
    Exit;
  end;
  if Trim(FCboDriver.Text) = '' then
  begin
    MessageDlg('Please enter or select a Driver Name.', mtWarning, [mbOK], 0);
    FCboDriver.SetFocus;
    Exit;
  end;
  ModalResult := mrOk;
end;

function TConnEditorForm.GetSettings: TDBX4OdbcConnSettings;
begin
  Result.ConnectionName := Trim(FEdtName.Text);
  Result.DriverName := Trim(FCboDriver.Text);
  Result.ConnectionString := Trim(FEdtConnStr.Text);
  Result.Database := Trim(FEdtDatabase.Text);
  Result.UserName := Trim(FEdtUser.Text);
  Result.Password := FEdtPassword.Text;
end;

function ShowDbx4OdbcConnectionDialog(
  const ATitle: string;
  AAllowRename: Boolean;
  var ASettings: TDBX4OdbcConnSettings): Boolean;
var
  LForm: TConnEditorForm;
begin
  LForm := TConnEditorForm.CreateDialog(ATitle, AAllowRename, ASettings);
  try
    Result := LForm.ShowModal = mrOk;
    if Result then
      ASettings := LForm.GetSettings;
  finally
    LForm.Free;
  end;
end;

end.
