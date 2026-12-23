# Author: The Friendly DBA
# Purpose: LEARNING ONLY. Run on a test or lab server, never in production.
#          Month-end reports for the Resource Governor demo: 8 sessions with the application
#          name MonthEndReports, each running the same heavy report again and again.
# Run:     .\Start-MonthEndReports.ps1 -Server VM05 -Report Sort     (-Report Sales or Sort)
# Stop:    create a file named STOP_REPORTS in this folder (or wait for -Minutes).
param(
    [Parameter(Mandatory)][string]$Server,
    [ValidateSet('Sales','Sort')][string]$Report = 'Sales',
    [int]$Sessions = 8,
    [int]$Minutes = 10,
    [string]$CredentialFile = '' # Export-Clixml of Get-Credential for a SQL login; empty = Windows login
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$stopFile = Join-Path $here 'STOP_REPORTS'; $logFile = Join-Path $here 'reports_status.log'
if (Test-Path $stopFile) { Remove-Item $stopFile }
$sql = @{
    # product pairs sold: a big join, mostly CPU
    Sales = 'DECLARE @x bigint; SELECT @x = COUNT_BIG(*) FROM dbo.OrderLines a JOIN dbo.OrderLines b ON b.ProductId = a.ProductId WHERE a.Qty + b.Qty > 1;'
    # every order line ranked by a wide text: a big sort, mostly memory
    Sort  = 'DECLARE @x bigint; SELECT @x = MAX(rn) FROM (SELECT ROW_NUMBER() OVER (ORDER BY CONVERT(char(400), CONCAT(ol.Price, ol.OrderId)), n.v) AS rn FROM dbo.OrderLines ol CROSS JOIN (VALUES (1),(2)) n(v)) d;'
}[$Report]
function Open-Session {
    $b = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
    $b['Data Source'] = $Server; $b['Initial Catalog'] = 'ToolkitShop'; $b['Encrypt'] = $false
    $b['TrustServerCertificate'] = $true; $b['Application Name'] = 'MonthEndReports'; $b['Workstation ID'] = 'RPT02'; $b['Pooling'] = $false
    if ($CredentialFile) {
        $cred = Import-Clixml $CredentialFile; $pw = $cred.Password.Copy(); $pw.MakeReadOnly()
        $c = New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString, (New-Object System.Data.SqlClient.SqlCredential($cred.UserName, $pw)))
    } else { $b['Integrated Security'] = $true; $c = New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString) }
    $c.Open(); $c
}
$runs = foreach ($i in 1..$Sessions) { $k = (Open-Session).CreateCommand(); $k.CommandText = $sql; $k.CommandTimeout = 0; @{ cmd = $k; task = $k.ExecuteNonQueryAsync() } }
"$(Get-Date -Format s) started $Sessions $Report reports on $Server" | Tee-Object -FilePath $logFile
$end = (Get-Date).AddMinutes($Minutes); $next = (Get-Date).AddSeconds(10); $done = 0; $failed = 0
while ((Get-Date) -lt $end -and -not (Test-Path $stopFile)) {
    Start-Sleep -Milliseconds 100
    foreach ($r in $runs) { if ($r.task.IsCompleted) { if ($r.task.IsFaulted) { $failed++ } else { $done++ }; $r.task = $r.cmd.ExecuteNonQueryAsync() } }
    if ((Get-Date) -ge $next) { "$(Get-Date -Format s) reports finished in the last 10 s: $done | errors: $failed" | Tee-Object -FilePath $logFile -Append; $done = 0; $failed = 0; $next = $next.AddSeconds(10) }
}
foreach ($r in $runs) { try { $r.cmd.Cancel() } catch { } }
Start-Sleep 1; foreach ($r in $runs) { $r.cmd.Connection.Dispose() }
if (Test-Path $stopFile) { Remove-Item $stopFile }
"$(Get-Date -Format s) stopped" | Tee-Object -FilePath $logFile -Append
