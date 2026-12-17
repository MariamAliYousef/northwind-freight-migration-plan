# Daily Infrastructure Health Check

## Overview

A PowerShell script that performs daily health checks and generates an HTML report with execution logs.

## What It Does

The script checks:

- **Windows Services:** Identifies stopped or missing critical services.
- **Disk Space:** Reports disks with less than 15% free space.
- **Certificates:** Identifies expired certificates and certificates expiring within 30 days.
- **Active Directory:** Identifies enabled accounts inactive for more than 90 days or with no recorded logon.

The script generates a timestamped HTML report and a separate execution log. It is read-only and does not automatically modify services or user accounts.

## Requirements

- Windows PowerShell 5.1 or later.
- Active Directory PowerShell module (RSAT).
- Appropriate permissions to read local system information and Active Directory.

## Configuration

Thresholds, monitored services, and report locations can be adjusted in the script's VARS section.

## How to Run

1. Save the script as `Daily-HealthCheck.ps1`.
2. Open PowerShell with the required permissions.
3. Run:

```powershell
cd "C:\Scripts\"
.\Daily-HealthCheck.ps1
```

For Preview mode run:
```powershell
cd "C:\Scripts\"
.\Daily-HealthCheck.ps1 -Preview
```

## Output

Reports and logs are saved automatically under:

```text
C:\HealthCheck\
├── Reports\
└── Logs\
```

The HTML report summarizes the check results and highlights warnings or execution errors.