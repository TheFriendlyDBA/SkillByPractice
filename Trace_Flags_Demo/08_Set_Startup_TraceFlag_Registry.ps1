<#
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every line before you run it. No warranty.

TEST 3 / TEST 5: add or remove a startup trace flag (-T) with PowerShell, the REGISTRY way.
This is exactly what SQL Server Configuration Manager does: it writes SQLArg0, SQLArg1, ... under
  HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\<instance ID>\MSSQLServer\Parameters
Run it ON the SQL Server machine, in PowerShell "Run as administrator".
The change is used at the NEXT start of the SQL Server service. Nothing is restarted here.

Examples
  .\08_Set_Startup_TraceFlag_Registry.ps1 -InstanceName MSSQLSERVER -TraceFlag 12606 -WhatIf
  .\08_Set_Startup_TraceFlag_Registry.ps1 -InstanceName MSSQLSERVER -TraceFlag 12606
  .\08_Set_Startup_TraceFlag_Registry.ps1 -InstanceName SQL2019     -TraceFlag 3226 -Remove
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$InstanceName = 'MSSQLSERVER',          # MSSQLSERVER = default instance
    [Parameter(Mandatory)][int]$TraceFlag,
    [switch]$Remove
)
$ErrorActionPreference = 'Stop'
$root = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server'

# 1. Instance name -> instance ID (e.g. MSSQL16.MSSQLSERVER). Never guess it from the version:
#    an in-place upgrade keeps the OLD ID (our SQL 2022 lab servers still use MSSQL14.MSSQLSERVER).
$instanceId = (Get-ItemProperty "$root\Instance Names\SQL").$InstanceName
if (-not $instanceId) { throw "Instance '$InstanceName' not found on $env:COMPUTERNAME." }
$key = "$root\$instanceId\MSSQLServer\Parameters"
Write-Output "Instance $InstanceName -> $instanceId"
Write-Output "Key      $key"

# 2. Current startup parameters
$props = Get-ItemProperty $key
$args_ = $props.PSObject.Properties | Where-Object Name -like 'SQLArg*' |
         Sort-Object { [int]($_.Name -replace 'SQLArg', '') }
Write-Output 'Before:'; $args_ | ForEach-Object { Write-Output ("  {0} = {1}" -f $_.Name, $_.Value) }

$want  = "-T$TraceFlag"                                     # uppercase T, no space
$found = $args_ | Where-Object { $_.Value -ceq $want }

if ($Remove) {
    if (-not $found) { Write-Output "$want is not a startup parameter. Nothing to do."; return }
    # Remove it, then renumber so SQLArg0..N stay without gaps.
    $keep = @($args_ | Where-Object { $_.Value -cne $want } | ForEach-Object Value)
    if ($PSCmdlet.ShouldProcess($key, "remove $want")) {
        $args_ | ForEach-Object { Remove-ItemProperty -Path $key -Name $_.Name }
        for ($i = 0; $i -lt $keep.Count; $i++) { New-ItemProperty -Path $key -Name "SQLArg$i" -Value $keep[$i] -PropertyType String | Out-Null }
    }
} else {
    if ($found) { Write-Output "$want is already there ($($found.Name)). Nothing to do."; return }
    # Warn about the two classic typos
    $args_ | Where-Object { $_.Value -ceq "-t$TraceFlag" -or $_.Value -eq "-T $TraceFlag" } |
        ForEach-Object { Write-Warning "Found '$($_.Value)' in $($_.Name): lowercase -t or a space is NOT the same as $want." }
    $next = "SQLArg$($args_.Count)"
    if ($PSCmdlet.ShouldProcess($key, "add $next = $want")) {
        New-ItemProperty -Path $key -Name $next -Value $want -PropertyType String | Out-Null
    }
}

Write-Output 'After:'
(Get-ItemProperty $key).PSObject.Properties | Where-Object Name -like 'SQLArg*' |
    Sort-Object { [int]($_.Name -replace 'SQLArg', '') } |
    ForEach-Object { Write-Output ("  {0} = {1}" -f $_.Name, $_.Value) }
Write-Output 'Restart the SQL Server service to use the change (on an AG: one replica at a time, secondary first).'
