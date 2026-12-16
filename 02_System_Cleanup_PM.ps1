# ==========================================================
# Script Name : 02_System_Cleanup_PM.ps1
# Description : ล้างไฟล์ขยะ (Temp, Prefetch, Recycle Bin) และสรุปพื้นที่ที่ได้คืน
# ==========================================================

Clear-Host
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "      IT SUPPORT : SYSTEM CLEANUP & PM TOOL       " -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan

# 1. วัดพื้นที่ว่าง Drive C: ก่อนทำความสะอาด
$driveBefore = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$freeBeforeMB = [math]::Round($driveBefore.FreeSpace / 1MB, 2)
Write-Host "`n[ก่อนดำเนินการ] พื้นที่ว่าง Drive C: = $([math]::Round($freeBeforeMB / 1024, 2)) GB" -ForegroundColor White

# 2. รายการโฟลเดอร์ไฟล์ขยะที่ต้องการล้าง
$tempFolders = @(
    "$env:TEMP\*",
    "C:\Windows\Temp\*",
    "C:\Windows\Prefetch\*"
)

Write-Host "`nกำลังกวาดล้างไฟล์ขยะในระบบ..." -ForegroundColor Green
foreach ($folder in $tempFolders) {
    Write-Host " -> กำลังล้าง: $folder" -ForegroundColor Gray
    # ข้ามไฟล์ที่ระบบกำลังใช้งานอยู่โดยไม่ให้ขึ้นตัวแดง Error
    Remove-Item -Path $folder -Recurse -Force -ErrorAction SilentlyContinue
}

# 3. ล้างถังขยะ (Recycle Bin)
Write-Host " -> กำลังเทถังขยะ (Recycle Bin)..." -ForegroundColor Gray
Clear-RecycleBin -Force -ErrorAction SilentlyContinue

# 4. วัดพื้นที่ว่าง Drive C: หลังทำความสะอาด
$driveAfter = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$freeAfterMB = [math]::Round($driveAfter.FreeSpace / 1MB, 2)
$cleanedMB = [math]::Round($freeAfterMB - $freeBeforeMB, 2)

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host "[หลังดำเนินการ] พื้นที่ว่าง Drive C: = $([math]::Round($freeAfterMB / 1024, 2)) GB" -ForegroundColor White
Write-Host "สรุปพื้นที่ที่ได้กลับคืนมาทั้งหมด: $cleanedMB MB" -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan