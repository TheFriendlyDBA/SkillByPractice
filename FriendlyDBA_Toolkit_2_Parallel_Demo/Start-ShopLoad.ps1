# Author: The Friendly DBA
# Purpose: LEARNING ONLY. Run on a test or lab server, never in production.
#          Production-like background load for the FriendlyDBA Toolkit demos: many app sessions
#          against ToolkitShop (01_Setup_ToolkitShop.sql) doing short reads and writes, a few
#          reports, and idle connections, so the problem session in a demo stands out.
# Run:     .\Start-ShopLoad.ps1 -Server VM05 -Minutes 30   (add -CredentialFile <file> for a SQL login)
# Stop:    create a file named STOP in this folder (or wait for -Minutes). Status every 10 s
#          goes to load_status.log in this folder.
param(
    [Parameter(Mandatory)][string]$Server,
    [int]$Minutes = 30,
    [int]$WebSessions = 24,      # ShopWeb: customer pages, product pages, search
    [int]$OrderSessions = 8,     # ShopAPI: place orders, update order status
    [int]$ReportSessions = 2,    # ShopReports: sales report every ~15 s (small #temp table)
    [int]$IdleSessions = 12,     # pooled connections that sit idle (sleeping, no open tran)
    [int]$ThinkMs = 400,         # average pause between calls per session
    [string]$CredentialFile = '' # Export-Clixml of Get-Credential for a SQL login; empty = Windows login
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$stopFile = Join-Path $here 'STOP'; $logFile = Join-Path $here 'load_status.log'
if (Test-Path $stopFile) { Remove-Item $stopFile }
$user = $null; $pw = $null
if ($CredentialFile) { $cred = Import-Clixml $CredentialFile; $user = $cred.UserName; $pw = $cred.Password.Copy(); $pw.MakeReadOnly() }

$shared = [hashtable]::Synchronized(@{ stop = $false; ops = @{}; errors = @{}; lastError = '' })
$deadline = (Get-Date).AddMinutes($Minutes)

$worker = {
    param($Server, $user, $pw, $role, $app, $host_, $thinkMs, $shared, $deadline)
    $rnd = New-Object System.Random ([guid]::NewGuid().GetHashCode())
    function Open() {
        $b = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
        $b['Data Source'] = $Server; $b['Initial Catalog'] = 'ToolkitShop'; $b['Encrypt'] = $false
        $b['TrustServerCertificate'] = $true; $b['Application Name'] = $app; $b['Workstation ID'] = $host_
        $b['Pooling'] = $false
        if ($user) { $c = New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString, (New-Object System.Data.SqlClient.SqlCredential($user, $pw))) }
        else { $b['Integrated Security'] = $true; $c = New-Object System.Data.SqlClient.SqlConnection($b.ConnectionString) }
        $c.Open(); return $c
    }
    function Call($c, [string]$proc, [hashtable]$p) {
        $k = $c.CreateCommand(); $k.CommandType = 'StoredProcedure'; $k.CommandText = $proc; $k.CommandTimeout = 60
        foreach ($n in $p.Keys) { [void]$k.Parameters.AddWithValue("@$n", $p[$n]) }
        $r = $k.ExecuteReader(); while ($r.Read()) { }; $r.Close()
    }
    function Count([string]$what, [string]$bucket = 'ops') {
        $h = $shared[$bucket]; [System.Threading.Monitor]::Enter($h)
        try { $h[$what] = 1 + [int]$h[$what] } finally { [System.Threading.Monitor]::Exit($h) }
    }
    $c = $null
    $cities = 'London','Leeds','Manchester','Glasgow','Bristol','Cardiff','Belfast','York'
    while (-not $shared.stop -and (Get-Date) -lt $deadline) {
        try {
            if ($null -eq $c -or $c.State -ne 'Open') { $c = Open }
            switch ($role) {
                'web' {
                    $x = $rnd.Next(100)
                    if ($x -lt 50)     { Call $c 'dbo.GetCustomerOrders' @{ CustomerId = $rnd.Next(1, 20001) }; Count 'GetCustomerOrders' }
                    elseif ($x -lt 85) { Call $c 'dbo.GetProduct' @{ ProductId = $rnd.Next(1, 501) }; Count 'GetProduct' }
                    else               { Call $c 'dbo.SearchCustomers' @{ City = $cities[$rnd.Next(8)] }; Count 'SearchCustomers' }
                    $pause = $rnd.Next([int]($thinkMs / 2), [int]($thinkMs * 1.5))
                }
                'order' {
                    if ($rnd.Next(100) -lt 70) {
                        Call $c 'dbo.PlaceOrder' @{ CustomerId = $rnd.Next(1, 20001); ProductId = $rnd.Next(1, 501); Qty = $rnd.Next(1, 5) }; Count 'PlaceOrder'
                    } else { Call $c 'dbo.UpdateOrderStatus' @{ OrderId = $rnd.Next(1, 200001) }; Count 'UpdateOrderStatus' }
                    $pause = $rnd.Next([int]($thinkMs / 2), [int]($thinkMs * 1.5))
                }
                'report' { Call $c 'dbo.SalesReport' @{ Days = $rnd.Next(7, 91) }; Count 'SalesReport'; $pause = $rnd.Next(10000, 20000) }
                'idle'   {
                    $k = $c.CreateCommand(); $k.CommandText = 'SELECT 1;'; [void]$k.ExecuteScalar(); Count 'IdlePing'
                    $pause = $rnd.Next(60000, 120000)
                }
            }
        } catch {
            Count $role 'errors'; $shared.lastError = "$role/$app : $($_.Exception.Message)"
            try { if ($c) { $c.Dispose() } } catch { }; $c = $null; $pause = 2000
        }
        $until = (Get-Date).AddMilliseconds($pause)
        while (-not $shared.stop -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 250 }
    }
    if ($c) { $c.Dispose() }
}

$plan = @()
for ($i = 1; $i -le $WebSessions; $i++)    { $plan += ,@('web',    'ShopWeb',     ('WEB{0:D2}' -f (($i - 1) % 4 + 1))) }
for ($i = 1; $i -le $OrderSessions; $i++)  { $plan += ,@('order',  'ShopAPI',     ('API{0:D2}' -f (($i - 1) % 2 + 1))) }
for ($i = 1; $i -le $ReportSessions; $i++) { $plan += ,@('report', 'ShopReports', 'RPT01') }
for ($i = 1; $i -le $IdleSessions; $i++)   { $plan += ,@('idle',   'ShopWeb',     ('WEB{0:D2}' -f (($i - 1) % 4 + 1))) }

$pool = [runspacefactory]::CreateRunspacePool(1, $plan.Count); $pool.Open()
$jobs = foreach ($p in $plan) {
    $ps = [powershell]::Create(); $ps.RunspacePool = $pool
    [void]$ps.AddScript($worker).AddArgument($Server).AddArgument($user).AddArgument($pw).AddArgument($p[0]).AddArgument($p[1]).AddArgument($p[2]).AddArgument($ThinkMs).AddArgument($shared).AddArgument($deadline)
    @{ ps = $ps; h = $ps.BeginInvoke() }
}
"$(Get-Date -Format s) started $($plan.Count) sessions on $Server until $($deadline.ToString('HH:mm:ss'))" | Tee-Object -FilePath $logFile

$last = @{}
while ((Get-Date) -lt $deadline -and -not (Test-Path $stopFile)) {
    Start-Sleep -Seconds 10
    foreach ($b in 'ops','errors') { [System.Threading.Monitor]::Enter($shared[$b]) }
    try { $ops = $shared.ops.Clone(); $err = $shared.errors.Clone() }
    finally { foreach ($b in 'ops','errors') { [System.Threading.Monitor]::Exit($shared[$b]) } }
    $total = ($ops.Values | Measure-Object -Sum).Sum; $prev = ($last.Values | Measure-Object -Sum).Sum; $last = $ops
    $line = "$(Get-Date -Format s) calls/s {0:N1} | " -f (($total - $prev) / 10)
    $line += (($ops.Keys | Sort-Object | ForEach-Object { "$_ $($ops[$_])" }) -join ', ')
    if ($err.Count) { $line += " | errors " + (($err.Keys | ForEach-Object { "$_ $($err[$_])" }) -join ', ') + " | last: $($shared.lastError)" }
    $line | Tee-Object -FilePath $logFile -Append
}
$shared.stop = $true
foreach ($j in $jobs) { try { [void]$j.ps.EndInvoke($j.h) } catch { }; $j.ps.Dispose() }
$pool.Close()
if (Test-Path $stopFile) { Remove-Item $stopFile }
"$(Get-Date -Format s) stopped" | Tee-Object -FilePath $logFile -Append
