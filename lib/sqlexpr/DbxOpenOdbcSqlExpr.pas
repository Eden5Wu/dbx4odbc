unit DbxOpenOdbcSqlExpr;

interface

uses
  Data.SqlExpr,
  DbxOpenOdbcCore;

// Supply one array per SQL marker, in SQL order, including repeated names.
// The component's connection must be open. The caller owns the transaction.
function ExecuteOdbcArray(AQuery: TSQLQuery;
  const AParameters: array of TOdbcArrayParameter): TOdbcArrayResult; overload;
function ExecuteOdbcArray(ADataSet: TSQLDataSet;
  const AParameters: array of TOdbcArrayParameter): TOdbcArrayResult; overload;

implementation

uses
  System.SysUtils,
  Data.DB,
  Data.DBXCommon,
  DbxOpenOdbcDriver;

function ExecuteArrayOnConnection(AConnection: TSQLConnection;
  const ASql: string; AParamCheck: Boolean;
  const AParameters: array of TOdbcArrayParameter): TOdbcArrayResult;
var
  Command: TDBXCommand;
  Parser: TParams;
  Sql: string;
begin
  if (AConnection = nil) or not AConnection.Connected then
    raise TDBXError.Create(TDBXErrorCodes.InvalidOperation,
      'Array DML requires an open TSQLConnection');

  Sql := ASql;
  if AParamCheck then
  begin
    Parser := TParams.Create(nil);
    try
      Sql := Parser.ParseSQL(ASql, False);
    finally
      Parser.Free;
    end;
  end;

  Command := AConnection.DBXConnection.CreateCommand;
  try
    Command.CommandType := TDBXCommandTypes.DbxSQL;
    Command.Text := Sql;
    Result := DbxOpenOdbcDriver.ExecuteOdbcArray(Command, AParameters);
  finally
    Command.Free;
  end;
end;

function ExecuteOdbcArray(AQuery: TSQLQuery;
  const AParameters: array of TOdbcArrayParameter): TOdbcArrayResult;
begin
  if AQuery = nil then
    raise EArgumentNilException.Create('AQuery');
  Result := ExecuteArrayOnConnection(AQuery.SQLConnection, AQuery.SQL.Text,
    AQuery.ParamCheck, AParameters);
end;

function ExecuteOdbcArray(ADataSet: TSQLDataSet;
  const AParameters: array of TOdbcArrayParameter): TOdbcArrayResult;
begin
  if ADataSet = nil then
    raise EArgumentNilException.Create('ADataSet');
  if ADataSet.CommandType <> ctQuery then
    raise TDBXError.Create(TDBXErrorCodes.NotSupported,
      'Array DML requires TSQLDataSet.CommandType = ctQuery');
  Result := ExecuteArrayOnConnection(ADataSet.SQLConnection, ADataSet.CommandText,
    ADataSet.ParamCheck, AParameters);
end;

end.
