# ==========================================================
# Script Name : 06_Auto_Backup_Folder.ps1
# Description : สำรองข้อมูลอัตโนมัติ (เลือกไดรฟ์ที่ไม่ใช่ C: อัตโนมัติ หรือกด M เพื่อเลือกเอง)
# ==========================================================

Clear-Host
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "       IT SUPPORT : SMART AUTO BACKUP TOOL        " -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan

Add-Type -AssemblyName System.Windows.Forms

# 1. เลือกโฟลเดอร์ต้นทางที่ต้องการสำรองข้อมูล
Write-Host "`n[ขั้นตอนที่ 1] กรุณาเลือก 'โฟลเดอร์ต้นทาง' ที่ต้องการแบ็กอัป..." -ForegroundColor Green
$sourceBrowser = New-Object System.Windows.Forms.FolderBrowserDialog
$sourceBrowser.Description = "เลือกโฟลเดอร์ต้นทางที่ต้องการสำรองข้อมูล (Source Folder)"

if ($sourceBrowser.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
    Write-Host "[ยกเลิก] คุณไม่ได้เลือกโฟลเดอร์ต้นทาง จบการทำงาน" -ForegroundColor Yellow
    exit
}
$sourcePath = $sourceBrowser.SelectedPath
$folderName = Split-Path $sourcePath -Leaf
Write-Host " -> ต้นทางที่เลือก: $sourcePath" -ForegroundColor White

# 2. สแกนหาไดรฟ์ทั้งหมดในเครื่อง "ที่ไม่ใช่ Drive C:" (DriveType 2 = Flash Drive, 3 = Local Disk)
Write-Host "`n[ขั้นตอนที่ 2] เลือกตำแหน่งเก็บไฟล์สำรอง (ตัด Drive C: ออกอัตโนมัติ)" -ForegroundColor Green
$availableDrives = Get-CimInstance Win32_LogicalDisk | Where-Object { 
    ($_.DriveType -eq 2 -or $_.DriveType -eq 3) -and ($_.DeviceID -ne "C:") 
}

$destRoot = ""

if ($availableDrives) {
    Write-Host "พบไดรฟ์สำรองที่ใช้งานได้ดังนี้:" -ForegroundColor White
    foreach ($drive in $availableDrives) {
        $letter = $drive.DeviceID.Replace(":", "")
        $freeGB = [math]::Round($drive.FreeSpace / 1GB, 2)
        $volName = if ($drive.VolumeName) { $drive.VolumeName } else { "Local Disk" }
        Write-Host "  [$letter] ไดรฟ์ $($drive.DeviceID) ($volName) - พื้นที่ว่าง $freeGB GB" -ForegroundColor Cyan
    }
    Write-Host "  [M] เลือกโฟลเดอร์เอง (Manual Browse)" -ForegroundColor Yellow
    Write-Host "  [X] ยกเลิกการทำงาน (Cancel)" -ForegroundColor Red

    $choice = (Read-Host "`nพิมพ์ตัวอักษรไดรฟ์ที่ต้องการ (เช่น D) หรือพิมพ์ M / X แล้วกด Enter").ToUpper()

    if ($choice -eq "X") {
        Write-Host "`n[ยกเลิก] ยกเลิกการสำรองข้อมูลเรียบร้อยครับ" -ForegroundColor Yellow
        exit
    } elseif ($choice -eq "M" -or $choice -eq "") {
        # สลับไปโหมดให้ผู้ใช้คลิกเลือกโฟลเดอร์ปลายทางเอง
        $destBrowser = New-Object System.Windows.Forms.FolderBrowserDialog
        $destBrowser.Description = "เลือกไดรฟ์หรือโฟลเดอร์ปลายทางด้วยตนเอง"
        if ($destBrowser.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
            Write-Host "[ยกเลิก] ไม่ได้เลือกปลายทาง จบการทำงาน" -ForegroundColor Yellow
            exit
        }
        $destRoot = $destBrowser.SelectedPath
    } elseif ($availableDrives.DeviceID -contains "${choice}:") {
        # สร้างโฟลเดอร์ Backups ในไดรฟ์ที่เลือกให้อัตโนมัติ
        $destRoot = "${choice}:\Backups"
        if (-not (Test-Path $destRoot)) {
            New-Item -Path $destRoot -ItemType Directory | Out-Null
        }
    } else {
        Write-Host "`n[Error] ตัวอักษรที่พิมพ์ไม่ตรงกับไดรฟ์ที่มีอยู่ กรุณารันใหม่อีกครั้งครับ" -ForegroundColor Red
        exit
    }
} else {
    # กรณีเครื่องไม่มี Drive D: หรือ Flash Drive เสียบอยู่เลย ให้เด้งหน้าต่างเลือกเองทันที
    Write-Host " -> ไม่พบไดรฟ์อื่นนอกจาก Drive C: กำลังเปิดหน้าต่างให้เลือกโฟลเดอร์เอง..." -ForegroundColor Yellow
    $destBrowser = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($destBrowser.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }
    $destRoot = $destBrowser.SelectedPath
}

# 3. สร้างชื่อโฟลเดอร์ปลายทางพร้อม วันที่_เวลา กันเซฟทับ
$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm"
$finalBackupPath = Join-Path -Path $destRoot -ChildPath "${folderName}_Backup_${timestamp}"

Write-Host "`nกำลังสำรองข้อมูลไปยัง: $finalBackupPath ..." -ForegroundColor Yellow

# 4. คัดลอกไฟล์ทั้งหมด
try {
    Copy-Item -Path $sourcePath -Destination $finalBackupPath -Recurse -Force -ErrorAction Stop
    $fileCount = (Get-ChildItem -Path $finalBackupPath -Recurse -File).Count
    
    Write-Host "`n==================================================" -ForegroundColor Cyan
    Write-Host "สำรองข้อมูลสำเร็จเรียบร้อย! (Backup Completed)" -ForegroundColor Green
    Write-Host "จำนวนไฟล์ที่สำรองทั้งหมด : $fileCount ไฟล์" -ForegroundColor White
    Write-Host "ตำแหน่งที่เก็บไฟล์สำรอง  : $finalBackupPath" -ForegroundColor Cyan
    Write-Host "==================================================" -ForegroundColor Cyan
} catch {
    Write-Host "`n[Error] เกิดข้อผิดพลาดระหว่างคัดลอกไฟล์: $($_.Exception.Message)" -ForegroundColor Red
}