<#****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

THE APP: a tiny "shipping report" window. Click "Run report" and it calls
dbo.usp_GetShipmentsByCarrier the same way a real .NET application does
(System.Data.SqlClient, default connection settings), and shows how long each call took.

The important detail: .NET connections run with ARITHABORT OFF. SSMS turns it ON.
That one difference gives the app and SSMS two separate cached plans.

TEST 1 (default): a small carrier first, then the big carrier 1.
    powershell -ExecutionPolicy Bypass -File .\02_The_App.ps1
Another instance or other carriers:
    powershell -ExecutionPolicy Bypass -File .\02_The_App.ps1 -Server 'VM05\SQL2022' -CarrierIDs 1

Login: if the credential file exists, it uses that SQL login; otherwise Windows
authentication. Create the file once with your own login (the password is encrypted for
your Windows account only):
    Get-Credential | Export-Clixml "$env:USERPROFILE\VM05_SqlLogin.xml"
****************************************************************************************#>

param(
    [string] $Server         = 'VM05\SQL2019',
    [int[]]  $CarrierIDs     = @(150, 1),
    [string] $CredentialFile = "$env:USERPROFILE\VM05_SqlLogin.xml",
    [int]    $Left           = -1,     # optional window position
    [int]    $Top            = -1
)

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

function New-AppConnection([string] $serverName) {
    $connectionString = "Server=$serverName;Database=ShippingDemo;Application Name=ShippingReportApp"
    if (Test-Path $CredentialFile) {
        $cred = Import-Clixml $CredentialFile
        $cred.Password.MakeReadOnly()
        $sqlCredential = New-Object System.Data.SqlClient.SqlCredential($cred.UserName, $cred.Password)
        return New-Object System.Data.SqlClient.SqlConnection($connectionString, $sqlCredential)
    }
    return New-Object System.Data.SqlClient.SqlConnection "$connectionString;Integrated Security=True"
}

# ---------- window ----------
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Shipping Report App'
$form.Size = New-Object System.Drawing.Size(900, 520)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 13)
$form.BackColor = [System.Drawing.Color]::White
if ($Left -ge 0 -and $Top -ge 0) {
    $form.StartPosition = 'Manual'
    $form.Location = New-Object System.Drawing.Point($Left, $Top)
} else { $form.StartPosition = 'CenterScreen' }

$serverLabel = New-Object System.Windows.Forms.Label
$serverLabel.Text = 'Server:'; $serverLabel.AutoSize = $true
$serverLabel.Location = New-Object System.Drawing.Point(20, 24)

$serverBox = New-Object System.Windows.Forms.ComboBox
$serverBox.DropDownStyle = 'DropDownList'
$serverBox.Width = 260; $serverBox.Location = New-Object System.Drawing.Point(95, 20)
[void] $serverBox.Items.AddRange(@('VM05\SQL2019', 'VM05\SQL2022', 'VM05'))
if (-not $serverBox.Items.Contains($Server)) { [void] $serverBox.Items.Add($Server) }
$serverBox.SelectedItem = $Server

$runButton = New-Object System.Windows.Forms.Button
$runButton.Text = 'Run report'; $runButton.Width = 160; $runButton.Height = 38
$runButton.Location = New-Object System.Drawing.Point(380, 17)

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.AutoSize = $true; $statusLabel.ForeColor = [System.Drawing.Color]::DimGray
$statusLabel.Location = New-Object System.Drawing.Point(560, 24)

$log = New-Object System.Windows.Forms.TextBox
$log.Multiline = $true; $log.ReadOnly = $true; $log.ScrollBars = 'Vertical'
$log.BackColor = [System.Drawing.Color]::White
$log.Font = New-Object System.Drawing.Font('Consolas', 15)
$log.Location = New-Object System.Drawing.Point(20, 75)
$log.Size = New-Object System.Drawing.Size(845, 385)
$log.Anchor = 'Top, Bottom, Left, Right'

$form.Controls.AddRange(@($serverLabel, $serverBox, $runButton, $statusLabel, $log))

function Write-Log([string] $line) { $log.AppendText($line + "`r`n") }

# ---------- the report ----------
$runButton.Add_Click({
    $runButton.Enabled = $false
    $serverName = [string] $serverBox.SelectedItem
    $connection = New-AppConnection $serverName
    try {
        $connection.Open()

        # Show the setting that matters (bit 64 of @@OPTIONS is ARITHABORT).
        $check = $connection.CreateCommand()
        $check.CommandText = "SELECT CASE WHEN @@OPTIONS & 64 = 64 THEN 'ON' ELSE 'OFF' END"
        if ($log.TextLength -gt 0) { Write-Log '' }
        Write-Log "Connected to $serverName   (ARITHABORT $($check.ExecuteScalar()))"

        foreach ($carrierID in $CarrierIDs) {
            $command = $connection.CreateCommand()
            $command.CommandType    = [System.Data.CommandType]::StoredProcedure
            $command.CommandText    = 'dbo.usp_GetShipmentsByCarrier'
            $command.CommandTimeout = 300
            [void] $command.Parameters.Add('@CarrierID', [System.Data.SqlDbType]::Int)
            $command.Parameters['@CarrierID'].Value = $carrierID

            # Run asynchronously so the window keeps painting while the report runs.
            $timer = [System.Diagnostics.Stopwatch]::StartNew()
            $pending = $command.BeginExecuteReader()
            while (-not $pending.IsCompleted) {
                $statusLabel.Text = 'Carrier {0}: running... {1:N1} s' -f $carrierID, $timer.Elapsed.TotalSeconds
                [System.Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 50
            }
            $reader = $command.EndExecuteReader($pending)
            $table = New-Object System.Data.DataTable
            $table.Load($reader)
            $reader.Close()
            $timer.Stop()

            $shipments = ($table.Rows | Measure-Object -Property Shipments -Sum).Sum
            Write-Log ('{0,-12} {1,9:N0} shipments  {2,8:N0} ms' -f "Carrier $carrierID", $shipments, $timer.ElapsedMilliseconds)
        }
        $statusLabel.Text = 'Done'
    }
    catch { Write-Log "ERROR: $($_.Exception.Message)"; $statusLabel.Text = 'Failed' }
    finally { $connection.Close(); $runButton.Enabled = $true }
})

[void] $form.ShowDialog()
