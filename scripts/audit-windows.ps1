$ErrorActionPreference = "Continue"

New-Item -ItemType Directory -Force reports | Out-Null

$report = @()

$report += "===== LIVE2D WINDOWS AUDIT ====="
$report += "Date: $(Get-Date)"
$report += ""

$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor
$gpu = Get-CimInstance Win32_VideoController
$computer = Get-CimInstance Win32_ComputerSystem

$report += "===== OPERATING SYSTEM ====="
$report += "Name: $($os.Caption)"
$report += "Version: $($os.Version)"
$report += "Build: $($os.BuildNumber)"
$report += "Architecture: $($os.OSArchitecture)"
$report += ""

$report += "===== CPU ====="
$report += "CPU: $($cpu.Name -join ', ')"
$report += "Cores: $($cpu.NumberOfCores -join ', ')"
$report += "Logical processors: $($cpu.NumberOfLogicalProcessors -join ', ')"
$report += ""

$report += "===== MEMORY ====="
$report += "Total RAM: $([math]::Round($computer.TotalPhysicalMemory / 1GB, 2)) GB"
$report += ""

$report += "===== GPU ====="

foreach ($device in $gpu) {
    $report += "Name: $($device.Name)"
    $report += "Driver: $($device.DriverVersion)"
    $report += "Driver Date: $($device.DriverDate)"
    $report += "Video Memory: $([math]::Round($device.AdapterRAM / 1GB, 2)) GB"
    $report += ""
}

$report += "===== STORAGE ====="

Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" |
ForEach-Object {
    $report += "Drive: $($_.DeviceID)"
    $report += "Size: $([math]::Round($_.Size / 1GB, 2)) GB"
    $report += "Free: $([math]::Round($_.FreeSpace / 1GB, 2)) GB"
    $report += ""
}

$report | Out-File reports/system-report.txt -Encoding utf8

Start-Process dxdiag.exe `
    -ArgumentList "/t reports/dxdiag.txt" `
    -Wait

Write-Host "Windows audit completed."
