# ========================= PARAMS =========================
param(
    [switch]$Preview
)

# ========================= VARS =========================

$ReportFolder = "C:\HealthCheck\Reports"
$LogFolder    = "C:\HealthCheck\Logs"

$DiskWarningThreshold  = 15            # Alert if free space is below 15%
$CertificateExpiryDays = 30            # Alert if certificate expires within 30 days
$StaleAccountDays      = 90            # Accounts inactive for 90 days

# Services not installed on this server will be reported as Not Installed.
$CriticalServices = @(
    "NTDS",
    "DNS",
    "Netlogon",
    "W32Time",
    "LanmanServer",
    "DFSR"
)


# ========================= Preview Mode =================
if ($Preview) {
    Write-Host "PREVIEW MODE - No checks will be executed."
    Write-Host ""
    Write-Host "The script will perform the following checks:"
    Write-Host "- Windows Services"
    Write-Host "- Disk Space"
    Write-Host "- Expiring Certificates"
    Write-Host "- Inactive Active Directory Accounts"
    Write-Host "- HTML Report Generation"
    Write-Host ""
    Write-Host "Preview completed. No changes were made."

    return
}

# ========================= REPORT INITIALIZATION =========================

$ErrorActionPreference = "Stop"

$Timestamp  = Get-Date -Format "yyyyMMdd_HHmmss"
$ReportPath = Join-Path $ReportFolder "HealthCheck_$Timestamp.html"
$LogPath    = Join-Path $LogFolder "HealthCheck_$Timestamp.log"

foreach ($Folder in @($ReportFolder, $LogFolder)) {
    if (-not (Test-Path $Folder)) {
        New-Item -Path $Folder -ItemType Directory -Force |
            Out-Null
    }
}

function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO"
    )

    $LogEntry = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [$Level] $Message"

    Add-Content -Path $LogPath -Value $LogEntry
}

Write-Log "Daily health check started on $env:COMPUTERNAME."

$ServiceResults      = @()
$DiskResults         = @()
$CertificateResults  = @()
$StaleAccountResults = @()
$ExecutionErrors     = @()

# ========================= 1. SERVICE CHECK =========================

foreach ($ServiceName in $CriticalServices) {

    try {
        $Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue

        if ($null -eq $Service) {
            $ServiceResults += [PSCustomObject]@{
                Service = $ServiceName
                Status  = "Not Installed"
                Result  = "INFO"
            }
            continue
        }

        $Result = if ($Service.Status -eq "Running") {
            "OK"
        } else {
            "WARNING"
        }

        $ServiceResults += [PSCustomObject]@{
            Service = $Service.DisplayName
            Status  = $Service.Status
            Result  = $Result
        }

        if ($Result -eq "WARNING") {
            Write-Log "Service $ServiceName is $($Service.Status)." "WARNING"
        }
    }
    catch {
        $Message = "Service check failed for $ServiceName : $_"
        $ExecutionErrors += $Message
        Write-Log $Message "ERROR"
    }
}

# ========================= 2. DISK SPACE CHECK =========================

try {
    $Disks = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3"

    foreach ($Disk in $Disks) {

        $FreeSpacePercent = [math]::Round(
            ($Disk.FreeSpace / $Disk.Size) * 100, 2
        )

        $Result = if ($FreeSpacePercent -lt $DiskWarningThreshold) {
            "WARNING"
        } else {
            "OK"
        }

        $DiskResults += [PSCustomObject]@{
            Drive       = $Disk.DeviceID
            TotalGB     = [math]::Round($Disk.Size / 1GB, 2)
            FreeGB      = [math]::Round($Disk.FreeSpace / 1GB, 2)
            FreePercent = "$FreeSpacePercent%"
            Result      = $Result
        }

        if ($Result -eq "WARNING") {
            Write-Log "Low disk space on $($Disk.DeviceID): $FreeSpacePercent% free." "WARNING"
        }
    }
}
catch {
    $Message = "Disk check failed: $_"
    $ExecutionErrors += $Message
    Write-Log $Message "ERROR"
}

# ========================= 3. CERTIFICATE CHECK =========================

try {
    $CertificateStore = "Cert:\LocalMachine\My"

    $Certificates     = Get-ChildItem -Path $CertificateStore

    $ExpiryLimit      = (Get-Date).AddDays($CertificateExpiryDays)

    foreach ($Certificate in $Certificates) {

        if ($Certificate.NotAfter -le $ExpiryLimit) {

            $DaysRemaining = [math]::Floor(
                ($Certificate.NotAfter - (Get-Date)).TotalDays
            )

            $Result = if ($DaysRemaining -lt 0) {
                "EXPIRED"
            } else {
                "OK"
            }

            $CertificateResults += [PSCustomObject]@{
                Subject       = $Certificate.Subject
                Thumbprint    = $Certificate.Thumbprint
                ExpiryDate    = $Certificate.NotAfter
                DaysRemaining = $DaysRemaining
                Result        = $Result
            }

            Write-Log "Certificate $($Certificate.Subject) expires in $DaysRemaining days." "WARNING"
        }
    }
}
catch {
    $Message = "Certificate check failed: $_"
    $ExecutionErrors += $Message
    Write-Log $Message "ERROR"
}

# ========================= 4. STALE AD ACCOUNT CHECK =========================

try {
    Import-Module ActiveDirectory -ErrorAction Stop

    $CutoffDate = (Get-Date).AddDays(-$StaleAccountDays)

    $ADUsers    = Get-ADUser -Filter * -Properties LastLogonDate, Enabled

    $StaleUsers = $ADUsers | Where-Object {
        $_.Enabled -eq $true -and (
            $null -eq $_.LastLogonDate -or
            $_.LastLogonDate -lt $CutoffDate
        )
    }

    foreach ($User in $StaleUsers) {

        $LastLogon = if ($null -eq $User.LastLogonDate) {
            "Never logged on"
        } else {
            $User.LastLogonDate
        }

        $StaleAccountResults += [PSCustomObject]@{
            Username    = $User.SamAccountName
            LastLogon   = $LastLogon
            Result      = "REVIEW"
        }
    }

    if ($StaleAccountResults.Count -gt 0) {
        Write-Log "$($StaleAccountResults.Count) enabled stale or never-used accounts require review." "WARNING"
    }
}
catch {
    $Message = "Active Directory check failed: $_"
    $ExecutionErrors += $Message
    Write-Log $Message "ERROR"
}

# ========================= 5. GENERATE HTML REPORT =========================

$WarningCount = @(
    $ServiceResults | Where-Object Result -eq "WARNING"
).Count + @(
    $DiskResults | Where-Object Result -eq "WARNING"
).Count + @(
    $CertificateResults | Where-Object {
        $_.Result -eq "WARNING" -or $_.Result -eq "EXPIRED"
    }
).Count + $StaleAccountResults.Count

$ErrorCount = $ExecutionErrors.Count

$OverallStatus = if ($ErrorCount -gt 0) {
    "CHECK EXECUTION ERRORS"
} elseif ($WarningCount -gt 0) {
    "ACTION REQUIRED"
} else {
    "HEALTHY"
}

$HtmlStyle = @"
<style>
body { font-family: Arial; margin: 25px; }
h1 { color: #243b53; }
h2 { color: #334e68; margin-top: 25px; }
table { border-collapse: collapse; width: 100%; }
th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
th { background-color: #e9eff5; }
p { line-height: 1.5; }
</style>
"@

$Html = @"
<html>
<head>
$HtmlStyle
</head>
<body>
<h1>Daily Infrastructure Health Check</h1>

<p><b>Server:</b> $env:COMPUTERNAME</p>
<p><b>Report Date:</b> $(Get-Date)</p>
<p><b>Overall Status:</b> $OverallStatus</p>
<p><b>Warnings:</b> $WarningCount</p>
<p><b>Execution Errors:</b> $ErrorCount</p>

<h2>1. Windows Services</h2>
$($ServiceResults | ConvertTo-Html -Fragment)

<h2>2. Disk Space</h2>
$($DiskResults | ConvertTo-Html -Fragment)

<h2>3. Expiring Certificates</h2>
$($CertificateResults | ConvertTo-Html -Fragment)

<h2>4. Stale Active Directory Accounts</h2>
$($StaleAccountResults | ConvertTo-Html -Fragment)

<h2>5. Execution Errors</h2>
$($ExecutionErrors | ForEach-Object {
    [PSCustomObject]@{ Error = $_ }
} | ConvertTo-Html -Fragment)

</body>
</html>
"@

try {
    Set-Content -Path $ReportPath -Value $Html -Encoding UTF8
    Write-Log "HTML report generated: $ReportPath."
}
catch {
    Write-Log "Failed to generate HTML report: $_" "ERROR"
    throw
}

Write-Log "Daily health check completed. Overall status: $OverallStatus."

Write-Output "Health check completed."
Write-Output "Overall Status: $OverallStatus"
Write-Output "Report: $ReportPath"
Write-Output "Log: $LogPath"
