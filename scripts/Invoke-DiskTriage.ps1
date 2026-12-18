[CmdletBinding()]
param(
    [ValidateSet('List', 'Quick', 'Deep')]
    [string]$Mode = 'List',

    [int]$DiskNumber = -1,

    [ValidateRange(30, 300)]
    [int]$SmartTimeoutSeconds = 120
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Format-Size {
    param([UInt64]$Bytes)
    if ($Bytes -ge 1TB) { return '{0:N2} TB' -f ($Bytes / 1TB) }
    if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
    return '{0:N2} MB' -f ($Bytes / 1MB)
}

function Get-SmartctlPath {
    $command = Get-Command smartctl -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    foreach ($candidate in @(
        "$env:ProgramFiles\smartmontools\bin\smartctl.exe",
        "${env:ProgramFiles(x86)}\smartmontools\bin\smartctl.exe"
    )) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    return $null
}

function Invoke-SmartctlReport {
    param(
        [Parameter(Mandatory)] [string]$Executable,
        [Parameter(Mandatory)] [int]$Number,
        [Parameter(Mandatory)] [string]$Destination,
        [Parameter(Mandatory)] [int]$TimeoutSeconds
    )

    $stderr = "$Destination.stderr.txt"
    $process = Start-Process -FilePath $Executable `
        -ArgumentList @('-x', '-d', 'sat', "\\.\PhysicalDrive$Number") `
        -NoNewWindow -PassThru -RedirectStandardOutput $Destination -RedirectStandardError $stderr
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        Stop-Process -Id $process.Id -Force
        Add-Content -LiteralPath $stderr -Value "Timed out after $TimeoutSeconds seconds."
        return @{ TimedOut = $true; ExitCode = $null }
    }
    return @{ TimedOut = $false; ExitCode = $process.ExitCode }
}

function Get-Recommendation {
    param(
        [Parameter(Mandatory)] $Disk,
        [string]$SmartText
    )

    $physicalWarning = $Disk.HealthStatus -ne 'Healthy' -or $Disk.OperationalStatus -notcontains 'Online' -or
        $SmartText -match '(?i)FAILING_NOW|UNCORRECTABLE|pending sector|reallocated sector|I/O error|read failure|SMART overall-health.*FAILED'

    if ($physicalWarning) {
        return 'STOP: do not repair or format. Create a sector-by-sector image with GNU ddrescue from SystemRescue, then work only with the image. If the drive clicks, vanishes, or has a burnt smell, power it off and use a recovery laboratory.'
    }
    if ($Disk.PartitionStyle -eq 'RAW' -or $Disk.PartitionStyle -eq 'Unknown') {
        return 'IMAGE FIRST: the disk is physically visible but its partition table is not usable. Create an image before TestDisk/PhotoRec or any logical recovery.'
    }
    return 'IMAGE FIRST: no immediate hardware warning was found by this short triage. Do not run chkdsk, repair, or format on the source. Make an image before any logical recovery. Formatting is only an option after the owner explicitly confirms that no data is needed.'
}

try {
    $allDisks = @(Get-Disk | Sort-Object Number)
    if ($Mode -eq 'List') {
        $allDisks | ForEach-Object {
            [pscustomobject]@{
                Number = $_.Number
                FriendlyName = $_.FriendlyName
                BusType = $_.BusType
                Size = Format-Size ([UInt64]$_.Size)
                PartitionStyle = $_.PartitionStyle
                Health = $_.HealthStatus
                OperationalStatus = ($_.OperationalStatus -join ', ')
            }
        } | Format-Table -AutoSize
        exit 0
    }

    if ($DiskNumber -lt 0) { throw 'Specify -DiskNumber after running List mode.' }
    $disk = Get-Disk -Number $DiskNumber
    $physical = Get-CimInstance Win32_DiskDrive | Where-Object { $_.Index -eq $DiskNumber } | Select-Object -First 1

    Write-Host ''
    Write-Host 'Selected disk:' -ForegroundColor Yellow
    [pscustomobject]@{
        Number = $disk.Number
        Model = if ($physical) { $physical.Model.Trim() } else { $disk.FriendlyName }
        Size = Format-Size ([UInt64]$disk.Size)
        BusType = $disk.BusType
        PartitionStyle = $disk.PartitionStyle
        Health = $disk.HealthStatus
        OperationalStatus = ($disk.OperationalStatus -join ', ')
    } | Format-List

    $confirmation = Read-Host "Type READONLY-$DiskNumber to confirm this exact source disk"
    if ($confirmation -ne "READONLY-$DiskNumber") { throw 'Confirmation did not match. Nothing was changed.' }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $evidenceDirectory = Join-Path $PSScriptRoot "..\evidence\triage-$stamp-disk$DiskNumber"
    New-Item -ItemType Directory -Path $evidenceDirectory -Force | Out-Null

    $partitions = @(Get-Partition -DiskNumber $DiskNumber -ErrorAction SilentlyContinue)
    $volumes = foreach ($partition in $partitions) {
        $volume = $partition | Get-Volume -ErrorAction SilentlyContinue
        [pscustomobject]@{
            PartitionNumber = $partition.PartitionNumber
            DriveLetter = $partition.DriveLetter
            Type = $partition.Type
            Size = Format-Size ([UInt64]$partition.Size)
            FileSystem = if ($volume) { $volume.FileSystem } else { $null }
            FileSystemLabel = if ($volume) { $volume.FileSystemLabel } else { $null }
            HealthStatus = if ($volume) { $volume.HealthStatus } else { $null }
        }
    }

    $report = [ordered]@{
        GeneratedAt = (Get-Date).ToString('o')
        Mode = $Mode
        Disk = [ordered]@{
            Number = $disk.Number
            Model = if ($physical) { $physical.Model.Trim() } else { $disk.FriendlyName }
            SerialNumber = if ($physical) { $physical.SerialNumber.Trim() } else { $null }
            SizeBytes = [UInt64]$disk.Size
            BusType = $disk.BusType
            PartitionStyle = $disk.PartitionStyle
            HealthStatus = $disk.HealthStatus
            OperationalStatus = @($disk.OperationalStatus)
        }
        Partitions = @($volumes)
        Smart = $null
        Recommendation = $null
    }

    $smartText = ''
    $smartctl = Get-SmartctlPath
    if ($smartctl) {
        $smartFile = Join-Path $evidenceDirectory 'smartctl-x.txt'
        $smartResult = Invoke-SmartctlReport -Executable $smartctl -Number $DiskNumber -Destination $smartFile -TimeoutSeconds $SmartTimeoutSeconds
        if (Test-Path -LiteralPath $smartFile) { $smartText = Get-Content -LiteralPath $smartFile -Raw }
        $report.Smart = @{ Available = $true; ExitCode = $smartResult.ExitCode; TimedOut = $smartResult.TimedOut; File = 'smartctl-x.txt' }
    } else {
        $report.Smart = @{ Available = $false; Note = 'smartctl was not found. Install smartmontools only from its official release page.' }
    }

    if ($Mode -eq 'Deep') {
        $report.DeepCheck = 'No surface scan was run. A surface scan can intensively read a failing source; use GNU ddrescue on a Linux rescue USB to image it first.'
    }
    $report.Recommendation = Get-Recommendation -Disk $disk -SmartText $smartText
    $report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $evidenceDirectory 'report.json') -Encoding utf8

    Write-Host "Report saved locally: $evidenceDirectory" -ForegroundColor Green
    Write-Host ''
    Write-Host 'Recommendation:' -ForegroundColor Yellow
    Write-Host $report.Recommendation
    Write-Host ''
    Write-Host 'The report directory is intentionally excluded from Git. Do not publish it.' -ForegroundColor DarkYellow
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
