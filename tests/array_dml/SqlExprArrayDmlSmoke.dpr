program SqlExprArrayDmlSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Data.DB,
  Data.DBXCommon,
  Data.SqlExpr,
  DbxOpenOdbcCore in '..\..\source\DbxOpenOdbcCore.pas',
  DbxOpenOdbcDriver in '..\..\source\DbxOpenOdbcDriver.pas',
  DbxOpenOdbcSqlExpr in '..\..\lib\sqlexpr\DbxOpenOdbcSqlExpr.pas',
  DbxOpenOdbcDialects in '..\..\source\DbxOpenOdbcDialects.pas',
  OdbcApi in '..\..\source\OdbcApi.pas';

const
  TableName = '#DbxSqlExprArrayDmlSmoke';

procedure Expect(Condition: Boolean; const MessageText: string);
begin
  if not Condition then
    raise Exception.Create(MessageText);
end;

function CountRows(Connection: TSQLConnection; const Filter: string): Integer;
var
  Query: TSQLQuery;
begin
  Query := TSQLQuery.Create(nil);
  try
    Query.SQLConnection := Connection;
    Query.SQL.Text := 'SELECT COUNT(*) FROM ' + TableName + Filter;
    Query.Open;
    Result := Query.Fields[0].AsInteger;
  finally
    Query.Free;
  end;
end;

procedure SeedRows(Connection: TSQLConnection);
var
  Command: TDBXCommand;
  Batch: TOdbcArrayResult;
begin
  Command := Connection.DBXConnection.CreateCommand;
  try
    Command.CommandType := TDBXCommandTypes.DbxSQL;
    Command.Text := 'CREATE TABLE ' + TableName +
      ' (id int PRIMARY KEY, amount int NOT NULL, note nvarchar(32) NULL)';
    Command.ExecuteUpdate;
    Command.Text := 'INSERT INTO ' + TableName + ' (id, amount) VALUES (?, ?)';
    // This call also checks that the original overload resolves in the same uses list.
    Batch := ExecuteOdbcArray(Command, [
      TOdbcArrayParameter.Int32([1, 2, 3]), TOdbcArrayParameter.Int32([0, 0, 0])]);
    Expect(Batch.Succeeded and (Batch.RowsAffected = 3), 'Expected three seed rows');
  finally
    Command.Free;
  end;
end;

procedure VerifyQuery(Connection: TSQLConnection);
var
  Query: TSQLQuery;
  Tx: TDBXTransaction;
  Batch: TOdbcArrayResult;
begin
  Query := TSQLQuery.Create(nil);
  try
    Query.SQLConnection := Connection;
    Query.SQL.Text := 'UPDATE ' + TableName +
      ' SET amount = :Amount, note = N''literal:keep'' WHERE id = :Id OR id = :Id';
    Query.ParamByName('Amount').AsInteger := 31;
    Query.ParamByName('Id').AsInteger := 3;
    Tx := Connection.BeginTransaction;
    try
      Batch := ExecuteOdbcArray(Query, [
        TOdbcArrayParameter.Int32([11, 22]),
        TOdbcArrayParameter.Int32([1, 2]), TOdbcArrayParameter.Int32([1, 2])]);
      Expect(Batch.Succeeded and (Batch.RowsAffected = 2), 'Expected two updated rows');
      Expect(CountRows(Connection, ' WHERE id IN (1, 2) AND amount = id * 11' +
        ' AND note = N''literal:keep''') = 2, 'Expected positional binding and a preserved literal');
      Expect((Query.ParamByName('Amount').AsInteger = 31) and
        (Query.ParamByName('Id').AsInteger = 3), 'Scalar parameter values changed');
    finally
      Connection.RollbackFreeAndNil(Tx);
    end;
    Expect(CountRows(Connection, ' WHERE amount = 0 AND note IS NULL') = 3,
      'TSQLConnection rollback must undo the batch');

    Query.SQL.Text := 'UPDATE ' + TableName + ' SET amount = :Amount WHERE id = :Id';
    Query.ParamByName('Amount').AsInteger := 31;
    Query.ParamByName('Id').AsInteger := 3;
    Expect(Query.ExecSQL = 1, 'Existing scalar TSQLQuery.ExecSQL failed');
    Expect(CountRows(Connection, ' WHERE id = 3 AND amount = 31') = 1,
      'Expected the scalar update to be visible');
  finally
    Query.Free;
  end;
  Writeln('PASS: TSQLQuery, repeated markers, existing transaction, scalar reuse');
end;

procedure VerifyDataSet(Connection: TSQLConnection);
var
  DataSet: TSQLDataSet;
  Tx: TDBXTransaction;
  Batch: TOdbcArrayResult;
begin
  DataSet := TSQLDataSet.Create(nil);
  try
    DataSet.SQLConnection := Connection;
    DataSet.CommandType := ctQuery;
    DataSet.CommandText := 'INSERT INTO ' + TableName + ' (id, amount) VALUES (:Id, :Amount)';
    Tx := Connection.BeginTransaction;
    try
      Batch := ExecuteOdbcArray(DataSet, [
        TOdbcArrayParameter.Int32([4, 1, 5]), TOdbcArrayParameter.Int32([40, 10, 50])]);
      Expect(not Batch.Succeeded and (Batch.RowsAffected = 2), 'Expected partial batch failure');
      Expect((Length(Batch.Statuses) = 3) and (Batch.Statuses[1] = oasError),
        'Expected the second parameter set to fail');
      Expect(CountRows(Connection, ' WHERE id IN (4, 5)') = 2, 'Expected two partial writes');
    finally
      Connection.RollbackFreeAndNil(Tx);
    end;
    Expect(CountRows(Connection, ' WHERE id IN (4, 5)') = 0, 'Expected rollback of partial writes');

    DataSet.ParamCheck := False;
    DataSet.CommandText := 'DELETE FROM ' + TableName + ' WHERE id = ?';
    Tx := Connection.BeginTransaction;
    try
      Batch := ExecuteOdbcArray(DataSet, [TOdbcArrayParameter.Int32([1, 2])]);
      Expect(Batch.Succeeded and (Batch.RowsAffected = 2), 'Expected two deleted rows');
      Connection.CommitFreeAndNil(Tx);
    finally
      if Tx <> nil then
        Connection.RollbackFreeAndNil(Tx);
    end;
    Expect(CountRows(Connection, ' WHERE id = 3') = 1, 'Expected the committed survivor');
    Expect(CountRows(Connection, '') = 1, 'Expected the deletes to commit');
  finally
    DataSet.Free;
  end;
  Writeln('PASS: TSQLDataSet, partial failure, explicit positional SQL, commit');
end;

procedure Run(const ConnectionString: string);
var
  Connection: TSQLConnection;
begin
  Connection := TSQLConnection.Create(nil);
  try
    Connection.LoginPrompt := False;
    Connection.DriverName := sDbxOpenOdbcDriverName;
    Connection.Params.Clear;
    Connection.Params.Values['DriverName'] := sDbxOpenOdbcDriverName;
    Connection.Params.Values['ConnectionString'] := ConnectionString;
    Connection.Open;
    SeedRows(Connection);
    VerifyQuery(Connection);
    VerifyDataSet(Connection);
  finally
    Connection.Free;
  end;
end;

var
  ConnectionString: string;

begin
  try
    ConnectionString := GetEnvironmentVariable('DBX_ARRAY_TEST_CONNECTION');
    if ConnectionString = '' then
      raise Exception.Create('Set DBX_ARRAY_TEST_CONNECTION for SQL Server ODBC Driver 17');
    Run(ConnectionString);
  except
    on E: Exception do
    begin
      Writeln('FAIL: ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
