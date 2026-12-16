# ==========================================================
# Script Name : 03_Software_Inventory_Report.ps1
# Description : ดึงรายชื่อโปรแกรมทั้งหมดในเครื่องและส่งออกเป็นไฟล์ CSV (Excel)
# ==========================================================

Clear-Host
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "     IT SUPPORT : SOFTWARE INVENTORY REPORT       " -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan

# 1. กำหนดชื่อไฟล์รายงานตามชื่อเครื่องและวันที่ปัจจุบัน
$computerName = $env:COMPUTERNAME
$dateStamp = Get-Date -Format "yyyy-MM-dd"
$outputFolder = if ($PSScriptRoot) { $PSScriptRoot } else { "$env:USERPROFILE\Desktop" }
$csvPath = "$outputFolder\Software_Inventory_${computerName}_${dateStamp}.csv"

Write-Host "`nกำลังสแกนรายชื่อโปรแกรมที่ติดตั้งในเครื่อง ($computerName)..." -ForegroundColor Green

# 2. ดึงข้อมูลโปรแกรมจาก Windows Registry (รองรับทั้ง 64-bit และ 32-bit)
$registryPaths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

$softwareList = Get-ItemProperty $registryPaths -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -ne $null -and $_.DisplayName -ne "" } |
    Select-Object @{Name="ComputerName"; Expression={$computerName}},
                  @{Name="SoftwareName"; Expression={$_.DisplayName}},
                  @{Name="Version"; Expression={$_.DisplayVersion}},
                  @{Name="Publisher"; Expression={$_.Publisher}},
                  @{Name="InstallDate"; Expression={$_.InstallDate}} |
    Sort-Object SoftwareName -Unique

# 3. บันทึกข้อมูลลงไฟล์ CSV (รองรับภาษาไทยด้วย UTF8)
$softwareList | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8

# 4. สรุปผลการทำงาน
$totalCount = $softwareList.Count
Write-Host "`nสแกนเสร็จสิ้น! พบโปรแกรมที่ติดตั้งทั้งหมด: $totalCount รายการ" -ForegroundColor Yellow
Write-Host "บันทึกไฟล์รายงานเรียบร้อยที่:" -ForegroundColor White
Write-Host " -> $csvPath" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan