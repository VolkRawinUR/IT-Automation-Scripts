# ==========================================================
# Script Name : 05_Auto_Install_Apps.ps1
# Description : ติดตั้งโปรแกรมพื้นฐานอัตโนมัติผ่าน winget พร้อมหน้าต่างยืนยันป้องกันการกดผิด
# ==========================================================

Clear-Host
# โหลดเครื่องมือสร้างหน้าต่าง Pop-up ของ Windows
Add-Type -AssemblyName System.Windows.Forms

# 1. รายชื่อโปรแกรมพื้นฐานที่จะติดตั้ง (เพิ่มหรือลบได้ในนี้ครับ)
$apps = @(
    @{ Name = "Google Chrome";          Id = "Google.Chrome" },
    @{ Name = "7-Zip";                  Id = "7zip.7zip" },
    @{ Name = "Adobe Acrobat Reader";   Id = "Adobe.Acrobat.Reader.64-bit" },
    @{ Name = "AnyDesk";                Id = "AnyDeskSoftwareGmbH.AnyDesk" },
    @{ Name = "Notepad++";              Id = "Notepad++.Notepad++" },
    @{ Name = "LINE";                   Id = "LINE.LINE" },
    @{ Name = "VLC Media Player";       Id = "VideoLAN.VLC" }
)

# สร้างข้อความรายชื่อโปรแกรมเพื่อโชว์ในหน้าต่าง Pop-up
$appListText = ($apps | ForEach-Object { "  • $($_.Name)" }) -join "`n"

$message = @"
คุณกำลังจะเริ่มติดตั้งโปรแกรมพื้นฐานอัตโนมัติ (จำนวน $($apps.Count) รายการ):

$appListText

--------------------------------------------------
• กด [Yes] เพื่อเริ่มดาวน์โหลดและติดตั้งทันที
• กด [No] หรือกด Enter เพื่อยกเลิกการทำงาน
"@

# 2. เด้งหน้าต่าง Pop-up ตรงกลางจอ (ตั้งค่า DefaultButton2 ให้ Enter = No กันกดผิด!)
$result = [System.Windows.Forms.MessageBox]::Show(
    $message,
    "IT SUPPORT - ยืนยันการติดตั้งโปรแกรมอัตโนมัติ",
    [System.Windows.Forms.MessageBoxButtons]::YesNo,
    [System.Windows.Forms.MessageBoxIcon]::Question,
    [System.Windows.Forms.MessageBoxDefaultButton]::Button2
)

# 3. ตรวจสอบการกดปุ่มของผู้ใช้
if ($result -ne [System.Windows.Forms.DialogResult]::Yes) {
    Write-Host "`n[ยกเลิกการทำงาน] ผู้ใช้กด No หรือข้ามขั้นตอน ไม่มีการติดตั้งโปรแกรมใดๆ" -ForegroundColor Yellow
    exit
}

# 4. เริ่มติดตั้งโปรแกรมทีละตัวเมื่อกด Yes
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "     IT SUPPORT : AUTO INSTALL BASIC APPS         " -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan

# เช็กว่าเครื่องมีคำสั่ง winget พร้อมใช้งานไหม
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "`n[Error] ไม่พบคำสั่ง winget ในเครื่องนี้ (กรุณาอัปเดต App Installer จาก Microsoft Store)" -ForegroundColor Red
    exit
}

foreach ($app in $apps) {
    Write-Host "`nกำลังตรวจสอบและติดตั้ง: $($app.Name) ($($app.Id))..." -ForegroundColor Green
    winget install --id $app.Id -e --silent --accept-package-agreements --accept-source-agreements
}

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host "ดำเนินการติดตั้งโปรแกรมครบทุกรายการเรียบร้อยแล้ว!" -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan