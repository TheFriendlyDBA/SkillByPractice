# Author: The Friendly DBA
# Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.
# A very small application. It calls SQL Server like a .NET program and writes what it saw to dbo.AppLog.
#   .\OrderApp.ps1 -Server YourLabServer -Test 1
#   With a SQL login:  -Credential (Get-Credential)

param([Parameter(Mandatory)][string]$Server, [ValidateSet(1,2,3)][int]$Test = 1, [switch]$XactAbort,
      [int]$KeepOpenSeconds = 60, [pscredential]$Credential)

function Connect-Db([string]$AppName) {
    $text = "Server=$Server;Database=TimeoutDemo;Application Name=$AppName;Pooling=false;"
    if ($Credential) {
        $password = $Credential.Password.Copy(); $password.MakeReadOnly()
        $login = New-Object System.Data.SqlClient.SqlCredential($Credential.UserName, $password)
        $connection = New-Object System.Data.SqlClient.SqlConnection($text, $login)
    } else { $connection = New-Object System.Data.SqlClient.SqlConnection($text + 'Integrated Security=true;') }
    $connection.Open(); $connection
}

function Invoke-Call([string]$Procedure, [hashtable]$Values) {
    $command = $app.CreateCommand()
    $command.CommandType = 'StoredProcedure'
    $command.CommandText = $Procedure
    # We do not set CommandTimeout, so .NET uses its default: 30 seconds
    foreach ($name in $Values.Keys) { [void]$command.Parameters.AddWithValue($name, $Values[$name]) }

    $number = $null; $message = $null
    $clock = [Diagnostics.Stopwatch]::StartNew()
    try   { [void]$command.ExecuteNonQuery() }
    catch { $e = $_.Exception.InnerException; $number = $e.Number; $message = $e.Message.Split('.')[0] }
    $ms = $clock.ElapsedMilliseconds
    Write-Log "$Procedure $($Values['@CustomerID'])" $ms $number $message
}

function Write-Log($Call, $Ms, $Number, $Message) {
    $c = $log.CreateCommand()
    $c.CommandText = 'INSERT dbo.AppLog (Test, AppCall, Waited_ms, ErrorNumber, ErrorText) VALUES (@t, @c, @m, @n, @e)'
    [void]$c.Parameters.AddWithValue('@t', "TEST $Test"); [void]$c.Parameters.AddWithValue('@c', $Call)
    [void]$c.Parameters.AddWithValue('@m', [int]$Ms)
    [void]$c.Parameters.AddWithValue('@n', $(if ($null -eq $Number)  { [DBNull]::Value } else { $Number }))
    [void]$c.Parameters.AddWithValue('@e', $(if ($null -eq $Message) { [DBNull]::Value } else { $Message }))
    [void]$c.ExecuteNonQuery()
    "$Call : $Ms ms $Number $Message"
}

$app = Connect-Db 'OrderApp'
$log = Connect-Db 'OrderApp log'
$warmup = $app.CreateCommand(); $warmup.CommandText = 'EXEC dbo.CustomerReport 2'; [void]$warmup.ExecuteNonQuery()

switch ($Test) {
    1 { Invoke-Call 'dbo.CustomerReport' @{ '@CustomerID' = 500 }
        Invoke-Call 'dbo.CustomerReport' @{ '@CustomerID' = 1 } }

    2 { Invoke-Call 'dbo.AddPayment' @{ '@CustomerID' = 7; '@Amount' = 5 } }

    3 { $setting = if ($XactAbort) { 'ON' } else { 'OFF' }
        $start = $app.CreateCommand()
        $start.CommandText = "SET XACT_ABORT $setting; BEGIN TRANSACTION; UPDATE dbo.Customers SET Balance = Balance - 5 WHERE CustomerID = 9;"
        [void]$start.ExecuteNonQuery()
        Invoke-Call 'dbo.CustomerReport' @{ '@CustomerID' = 1 }
        Start-Sleep $KeepOpenSeconds }          # the app does not roll back, and the connection stays open
}
$app.Close(); $log.Close()
