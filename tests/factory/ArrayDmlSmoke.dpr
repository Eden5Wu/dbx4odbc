program ArrayDmlSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Variants,
  Data.FmtBcd,
  Data.DBXCommon,
  DBX4ODBC.Factory in '..\..\lib\factory\DBX4ODBC.Factory.pas',
  DbxOpenOdbcCore in '..\..\source\DbxOpenOdbcCore.pas',
  DbxOpenOdbcDriver in '..\..\source\DbxOpenOdbcDriver.pas',
  DbxOpenOdbcDialects in '..\..\source\DbxOpenOdbcDialects.pas',
  OdbcApi in '..\..\source\OdbcApi.pas';

const
  TableName = '#DbxArrayDmlSmoke';
  InsertSql = 'INSERT INTO ' + TableName + ' (id, label, amount) VALUES (?, ?, ?)';
  UnicodeLabel = #$6E2C#$8A66;
  StandardAmount = '1234567890.1234';
  WideAmount = '1234567890123456789012345678901234.1234';
  LargeId: Int64 = 3000000000;

procedure Expect(Condition: Boolean; const Description: string);
begin
  if not Condition then
    raise Exception.Create(Description);
end;

function QueryCount(Factory: TDBX4ODBCFactory; const Filter: string = ''): Integer;
var
  Command: TDBXCommand;
  Reader: TDBXReader;
begin
  Command := Factory.Prepare('SELECT COUNT(*) FROM ' + TableName + Filter);
  try
    Reader := Command.ExecuteQuery;
    try
      Expect(Reader.Next, 'Expected a count from the temporary table');
      Result := Reader.Value[0].GetInt32;
    finally
      Reader.Free;
    end;
  finally
    Command.Free;
  end;
end;

procedure VerifyPartialFailure(Factory: TDBX4ODBCFactory; Command: TDBXCommand;
  const Amount: TBcd);
var
  Tx: TDBXTransaction;
  Batch: TOdbcArrayResult;
  Diagnostic: TOdbcArrayDiagnostic;
  FoundDuplicate: Boolean;
begin
  Tx := Factory.GetConnection.BeginTransaction(TDBXIsolations.ReadCommitted);
  try
    Batch := ExecuteOdbcArray(Command, [
      TOdbcArrayParameter.BigInt([1, 1, 2]),
      TOdbcArrayParameter.Unicode([UnicodeLabel, '', ''], 31, [False, False, True]),
      TOdbcArrayParameter.Decimal([Amount, Amount, Amount], 38, 4)]);
    Expect(Batch.ExecutionCompleted and not Batch.Succeeded, 'Expected partial failure');
    Expect((Batch.ProcessedCount = 3) and (Batch.RowsAffected = 2),
      'Expected three processed sets and two affected rows');
    Expect((Length(Batch.Statuses) = 3) and (Batch.Statuses[0] = oasSuccess) and
      (Batch.Statuses[1] = oasError) and (Batch.Statuses[2] = oasSuccess),
      'Expected success/error/success');
    FoundDuplicate := False;
    for Diagnostic in Batch.Diagnostics do
      if (Diagnostic.NativeError = 2627) and (Diagnostic.SqlState = '23000') then
        FoundDuplicate := True;
    Expect(FoundDuplicate, 'Expected primary-key diagnostic');
    Expect(QueryCount(Factory, ' WHERE id IN (1, 2)') = 2,
      'Successful sets must be visible in the caller transaction');
  finally
    Factory.GetConnection.RollbackFreeAndNil(Tx);
  end;
  Expect(QueryCount(Factory) = 0, 'Rollback must remove both writes');
  Tx := Factory.GetConnection.BeginTransaction(TDBXIsolations.ReadCommitted);
  try
    Expect(Factory.Execute(Command, VarArrayOf([3, UnicodeLabel, StandardAmount])) = 1,
      'Existing scalar command should still execute');
    Expect(QueryCount(Factory, ' WHERE id = 3') = 1, 'Expected the scalar insert');
  finally
    Factory.GetConnection.RollbackFreeAndNil(Tx);
  end;
  Writeln('PASS: partial failure, diagnostics, rollback and scalar reuse');
end;

procedure VerifySuccessfulDml(Factory: TDBX4ODBCFactory; InsertCommand: TDBXCommand;
  const Amount: TBcd);
var
  Tx: TDBXTransaction;
  Command: TDBXCommand;
  Batch: TOdbcArrayResult;
  WideBcd: TBcd;
begin
  WideBcd := StrToBcd(WideAmount, TFormatSettings.Invariant);
  Tx := Factory.GetConnection.BeginTransaction(TDBXIsolations.ReadCommitted);
  try
    Batch := ExecuteOdbcArray(InsertCommand, [
      TOdbcArrayParameter.BigInt([LargeId, 2, 3]),
      TOdbcArrayParameter.Unicode([UnicodeLabel, '', ''], 31, [False, False, True]),
      TOdbcArrayParameter.Decimal([WideBcd, Amount, Amount], 38, 4)]);
    Expect(Batch.Succeeded and (Batch.ProcessedCount = 3) and (Batch.RowsAffected = 3),
      'Expected three successful inserts');
    Expect(QueryCount(Factory, ' WHERE id = 3000000000 AND label = N''' +
      UnicodeLabel + ''' AND amount = ' + WideAmount) = 1,
      'Bigint, Unicode and decimal(38,4) must round-trip exactly');
    Expect(QueryCount(Factory, ' WHERE id = 2 AND label = N''''') = 1,
      'An empty string must round-trip');
    Expect(QueryCount(Factory, ' WHERE id = 3 AND label IS NULL') = 1,
      'NULL must remain distinct from an empty string');

    Command := Factory.Prepare('UPDATE ' + TableName + ' SET label = ? WHERE id <= ?');
    try
      Batch := ExecuteOdbcArray(Command, [
        TOdbcArrayParameter.Unicode([UnicodeLabel, ''], 31),
        TOdbcArrayParameter.Int32([3, 0])]);
      Expect(Batch.Succeeded and (Batch.ProcessedCount = 2) and (Batch.RowsAffected = 2),
        'Expected two successful update sets with row counts of two and zero');
      Expect(QueryCount(Factory, ' WHERE label = N''' + UnicodeLabel + '''') = 3,
        'Expected both matching rows to be updated');
    finally
      Command.Free;
    end;

    Command := Factory.Prepare('DELETE FROM ' + TableName + ' WHERE id = ?');
    try
      Batch := ExecuteOdbcArray(Command, [TOdbcArrayParameter.Int32([2, 3])]);
      Expect(Batch.Succeeded and (Batch.RowsAffected = 2), 'Expected two deleted rows');
      Batch := ExecuteOdbcArray(Command, [TOdbcArrayParameter.Int32([2, 3])]);
      Expect(Batch.Succeeded and (Batch.RowsAffected = 0), 'Expected a successful no-match batch');
      Batch := ExecuteOdbcArray(Command, [TOdbcArrayParameter.Int32([2])]);
      Expect(Batch.Succeeded and (Batch.RowsAffected = 0),
        Format('Expected a successful no-match single set, got completed=%s processed=%d rows=%d status=%d',
          [BoolToStr(Batch.ExecutionCompleted, True), Batch.ProcessedCount,
           Batch.RowsAffected, Ord(Batch.Statuses[0])]));
    finally
      Command.Free;
    end;
    Factory.GetConnection.CommitFreeAndNil(Tx);
  finally
    if Tx <> nil then
      Factory.GetConnection.RollbackFreeAndNil(Tx);
  end;
  Expect(QueryCount(Factory, ' WHERE id = 3000000000') = 1, 'Expected the committed row');
  Writeln('PASS: INSERT, UPDATE, DELETE, zero affected rows and exact input values');
end;

procedure VerifyInputs(Factory: TDBX4ODBCFactory; InsertCommand: TDBXCommand;
  const Amount: TBcd);
var
  Batch: TOdbcArrayResult;
  Command: TDBXCommand;
  Rejected: Boolean;
begin
  Batch := ExecuteOdbcArray(InsertCommand, [
    TOdbcArrayParameter.BigInt([]), TOdbcArrayParameter.Unicode([], 31),
    TOdbcArrayParameter.Decimal([], 38, 4)]);
  Expect(Batch.Succeeded and (Batch.ProcessedCount = 0) and (Batch.RowsAffected = 0),
    'Expected empty typed columns to be a no-op');
  Rejected := False;
  try
    ExecuteOdbcArray(InsertCommand, [
      TOdbcArrayParameter.BigInt([1, 2]), TOdbcArrayParameter.Unicode([UnicodeLabel], 31),
      TOdbcArrayParameter.Decimal([Amount, Amount], 38, 4)]);
  except
    on E: EArgumentException do
      Rejected := True;
  end;
  Expect(Rejected, 'Expected unequal input arrays to be rejected');
  Rejected := False;
  try
    ExecuteOdbcArray(InsertCommand, [TOdbcArrayParameter.BigInt([1])]);
  except
    on E: EArgumentException do
      Rejected := True;
  end;
  Expect(Rejected, 'Expected a wrong parameter count to be rejected');

  Command := Factory.Prepare('SELECT CAST(? AS int)');
  try
    Rejected := False;
    try
      ExecuteOdbcArray(Command, [TOdbcArrayParameter.Int32([1, 2])]);
    except
      on E: TDBXError do
        Rejected := E.ErrorCode = TDBXErrorCodes.NotSupported;
    end;
    Expect(Rejected, 'Expected a result-producing command to be rejected');
  finally
    Command.Free;
  end;
  Expect(QueryCount(Factory) = 0, 'Invalid and empty input must leave the table untouched');
  Writeln('PASS: empty input, parameter counts and result-set rejection');
end;

procedure Run(const ConnectionString: string);
var
  Factory: TDBX4ODBCFactory;
  InsertCommand: TDBXCommand;
  Amount: TBcd;
begin
  Amount := StrToBcd(StandardAmount, TFormatSettings.Invariant);
  Factory := TDBX4ODBCFactory.Create(ConnectionString);
  try
    Factory.Execute('CREATE TABLE ' + TableName +
      ' (id bigint PRIMARY KEY, label nvarchar(31) NULL, amount decimal(38,4) NOT NULL)');
    InsertCommand := Factory.Prepare(InsertSql);
    try
      VerifyInputs(Factory, InsertCommand, Amount);
      VerifyPartialFailure(Factory, InsertCommand, Amount);
      VerifySuccessfulDml(Factory, InsertCommand, Amount);
    finally
      InsertCommand.Free;
    end;
  finally
    Factory.Free;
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
