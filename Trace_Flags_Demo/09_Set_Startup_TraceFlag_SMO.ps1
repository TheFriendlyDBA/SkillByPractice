<#
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every line before you run it. No warranty.

TEST 3 / TEST 5: add or remove a startup trace flag (-T) with PowerShell, the SMO / WMI way
(the same WMI provider SQL Server Configuration Manager uses). StartupParameters is ONE string,
parameters separated by semicolons:  -dC:\...\master.mdf;-eC:\...\ERRORLOG;-lC:\...\mastlog.ldf;-T12606
Run it ON the SQL Server machine (or point -ComputerName at it), as an administrator.
Needs SMO (it comes with SQL Server, or Install-Module SqlServer). Used at the NEXT service start.

Examples
  .\09_Set_Startup_TraceFlag_SMO.ps1 -InstanceName MSSQLSERVER -TraceFlag 12606 -WhatIf
  .\09_Set_Startup_TraceFlag_SMO.ps1 -InstanceName MSSQLSERVER -TraceFlag 12606
  .\09_Set_Startup_TraceFlag_SMO.ps1 -InstanceName SQL2019     -TraceFlag 3226 -Remove
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ComputerName = $env:COMPUTERNAME,
    [string]$InstanceName = 'MSSQLSERVER',
    [Parameter(Mandatory)][int]$TraceFlag,
    [switch]$Remove
)
$ErrorActionPreference = 'Stop'
[void][Reflection.Assembly]::LoadWithPartialName('Microsoft.SqlServer.SqlWmiManagement')

# Service name: MSSQLSERVER for the default instance, MSSQL$<name> for a named instance
$serviceName = if ($InstanceName -eq 'MSSQLSERVER') { 'MSSQLSERVER' } else { 'MSSQL$' + $InstanceName }
$wmi = New-Object Microsoft.SqlServer.Management.Smo.Wmi.ManagedComputer $ComputerName
$svc = $wmi.Services | Where-Object { $_.Name -eq $serviceName }
if (-not $svc) { throw "Service $serviceName not found on $ComputerName." }

$list = @($svc.StartupParameters -split ';' | Where-Object { $_ })
Write-Output "Service $serviceName on $ComputerName"
Write-Output 'Before:'; $list | ForEach-Object { Write-Output "  $_" }

$want = "-T$TraceFlag"
if ($Remove) {
    if ($list -cnotcontains $want) { Write-Output "$want is not a startup parameter. Nothing to do."; return }
    $new = $list | Where-Object { $_ -cne $want }
} else {
    if ($list -ccontains $want) { Write-Output "$want is already there. Nothing to do."; return }
    $new = $list + $want
}
if ($PSCmdlet.ShouldProcess("$ComputerName\$serviceName", "StartupParameters = $($new -join ';')")) {
    $svc.StartupParameters = $new -join ';'
    $svc.Alter()
}
$svc.Refresh()
Write-Output 'After:'; $svc.StartupParameters -split ';' | Where-Object { $_ } | ForEach-Object { Write-Output "  $_" }
Write-Output 'Restart the SQL Server service to use the change (on an AG: one replica at a time, secondary first).'
