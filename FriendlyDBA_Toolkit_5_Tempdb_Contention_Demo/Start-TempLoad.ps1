# Lab load for video 5: N sessions call dbo.usp_ShopReport in a loop and report calls per second.
# calls/s = calls in a round / the round's real length.
# Writes temp_status.log (UTF-16) every 5 s; stop with a STOP file in this folder or after -Minutes.
param([string]$Server = 'VM05\SQL2022', [int]$Sessions = 40, [double]$Minutes = 5, [string]$CredentialFile = '') # CredentialFile: Export-Clixml of Get-Credential for a SQL login; empty = Windows login
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$sqlCred = $null; if ($CredentialFile) { $cred = Import-Clixml $CredentialFile; $pw = $cred.Password.Copy(); $pw.MakeReadOnly(); $sqlCred = New-Object System.Data.SqlClient.SqlCredential($cred.UserName, $pw) }
$log = "$root\temp_status.log"; Remove-Item "$root\STOP" -ErrorAction SilentlyContinue
$cs = "Server=$Server;Database=TempdbDemo;Encrypt=False;TrustServerCertificate=True;Application Name=ShopReports;Pooling=False"; if (-not $sqlCred) { $cs += ";Integrated Security=True" }
$batch = "SET NOCOUNT ON; DECLARE @end datetime2 = DATEADD(second, 5, SYSDATETIME()), @n int = 0; WHILE SYSDATETIME() < @end BEGIN EXEC dbo.usp_ShopReport; SET @n += 1; END; SELECT @n;"
$adm = New-Object System.Data.SqlClient.SqlConnection(($cs -replace 'ShopReports','load monitor'), $sqlCred); $adm.Open()
$conns = 1..$Sessions | ForEach-Object { $c = New-Object System.Data.SqlClient.SqlConnection($cs, $sqlCred); $c.Open(); $c }
$stopAt = (Get-Date).AddMinutes($Minutes)
while ((Get-Date) -lt $stopAt -and -not (Test-Path "$root\STOP")) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $tasks = foreach ($c in $conns) { $k = $c.CreateCommand(); $k.CommandText = $batch; $k.CommandTimeout = 60; $k.ExecuteScalarAsync() }
    try { [Threading.Tasks.Task]::WaitAll($tasks) } catch { "$(Get-Date -Format s) error $((($tasks | Where-Object IsFaulted | ForEach-Object { $_.Exception.InnerException.Message }) | Select-Object -Unique) -join ' / ')" | Out-File $log -Append -Encoding Unicode; Start-Sleep 2; continue }
    $sum = ($tasks | ForEach-Object { [int]$_.Result } | Measure-Object -Sum).Sum; $secs = [math]::Max($sw.Elapsed.TotalSeconds, 5)
    $k = $adm.CreateCommand(); $k.CommandText = "INSERT dbo.LoadResults (session_id, calls) VALUES (0, $([int]($sum / $secs)))"; [void]$k.ExecuteNonQuery()
    "{0} calls/s {1:n0} | sessions {2} | round {3:n1} s" -f (Get-Date -Format s), ($sum / $secs), $Sessions, $secs | Out-File $log -Append -Encoding Unicode
}
$conns | ForEach-Object { $_.Close() }; $adm.Close()
