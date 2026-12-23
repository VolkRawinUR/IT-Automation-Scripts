# ==============================================================================
# Script Name : Setup_PrintServer_Win11.ps1
# Description : ตั้งค่าเครื่องแม่ Windows 11 สำหรับแชร์เครื่องพิมพ์ EPSON LQ-300+II ให้ Win 7
#               แก้ Error 0x00000040 และ Access is denied
# ==============================================================================

# ---------- [1] ตัวแปรตั้งค่า (แก้ไขได้ตรงนี้) ----------
$ServerName = "pui"          # ชื่อเครื่องแม่
$ShareName  = "LQ300"        # ชื่อแชร์เครื่องพิมพ์
$PrintUser  = "printshare"   # ชื่อบัญชีผู้ใช้สำหรับแชร์เครื่องพิมพ์
$PrintPass  = "123456"       # รหัสผ่านบัญชีผู้ใช้
# -----------------------------------------------------

Add-Type -AssemblyName System.Windows.Forms

# ตรวจสอบสิทธิ์ Administrator
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[ERROR] กรุณาคลิกขวาแล้วเลือก Run as administrator เท่านั้น!" -ForegroundColor Red
    Read-Host "กด Enter เพื่อออก"
    exit
}

Clear-Host
Write-Host "==========================================================================" -ForegroundColor Cyan
Write-Host "   VOLKGAARD TECH : WINDOWS 11 PRINT SERVER SETUP (EPSON LQ-300+II)       " -ForegroundColor Yellow
Write-Host "==========================================================================" -ForegroundColor Cyan
Write-Host " เครื่องแม่   : $ServerName" -ForegroundColor White
Write-Host " ชื่อแชร์     : \\$ServerName\$ShareName" -ForegroundColor White
Write-Host " บัญชีผู้ใช้  : $ServerName\$PrintUser | รหัสผ่าน: $PrintPass" -ForegroundColor Magenta
Write-Host "--------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  [1] เริ่มตั้งค่า Registry + Spooler + สร้างบัญชี $PrintUser" -ForegroundColor Green
Write-Host "  [X] ยกเลิกและออกจากโปรแกรม (Cancel)" -ForegroundColor Red
Write-Host "==========================================================================" -ForegroundColor Cyan

$choice = (Read-Host "`nเลือกคำสั่ง [1] หรือ [X]").ToUpper()
if ($choice -ne "1") {
    Write-Host "`n[ยกเลิก] ผู้ใช้ยกเลิกการทำงาน ไม่มีการแก้ไขระบบใดๆ" -ForegroundColor Red
    Start-Sleep -Seconds 1
    exit
}

# Pop-up ยืนยันอีกครั้งกันกดพลาด
$confirm = [System.Windows.Forms.MessageBox]::Show(
    "ยืนยันการตั้งค่าเครื่องแม่ $ServerName ($ShareName) หรือไม่?`n`n1. เปิด RPC over named pipes`n2. ปิดบังคับเข้ารหัส RPC`n3. รีสตาร์ต Print Spooler`n4. สร้าง/อัปเดตบัญชี $PrintUser (Admin)`n`n(กด No เพื่อยกเลิก)",
    "ยืนยันการตั้งค่า Print Server",
    [System.Windows.Forms.MessageBoxButtons]::YesNo,
    [System.Windows.Forms.MessageBoxIcon]::Question
)

if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
    Write-Host "`n[ยกเลิก] ยกเลิกการตั้งค่าเรียบร้อยแล้ว" -ForegroundColor Red
    exit
}

Write-Host "`n[1/4] กำลังตั้งค่า Registry (RPC over named pipes & ปิดการบังคับเข้ารหัส)..." -ForegroundColor Cyan
try {
    $rpcPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC"
    if (-not (Test-Path $rpcPath)) { New-Item -Path $rpcPath -Force | Out-Null }
    Set-ItemProperty -Path $rpcPath -Name "RpcUseNamedPipeProtocol" -Value 1 -Type DWord -Force

    $printPath = "HKLM:\System\CurrentControlSet\Control\Print"
    Set-ItemProperty -Path $printPath -Name "RpcAuthnLevelPrivacyEnabled" -Value 0 -Type DWord -Force
    Write-Host "   [OK] ตั้งค่า Registry ทั้ง 2 จุดเรียบร้อย" -ForegroundColor Green
} catch {
    Write-Host "   [ERROR] ตั้งค่า Registry ไม่สำเร็จ: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "`n[2/4] กำลังรีสตาร์ตบริการ Print Spooler..." -ForegroundColor Cyan
net stop spooler | Out-Null
Start-Sleep -Seconds 1
net start spooler | Out-Null
Write-Host "   [OK] รีสตาร์ต Print Spooler เรียบร้อย" -ForegroundColor Green

Write-Host "`n[3/4] กำลังตรวจสอบและสร้างบัญชีผู้ใช้ '$PrintUser'..." -ForegroundColor Cyan
$userExists = Get-LocalUser -Name $PrintUser -ErrorAction SilentlyContinue
if (-not $userExists) {
    $secPass = ConvertTo-SecureString $PrintPass -AsPlainText -Force
    New-LocalUser -Name $PrintUser -Password $secPass -FullName "Print Share Account" -PasswordNeverExpires -UserMayNotChangePassword | Out-Null
    Write-Host "   [OK] สร้างบัญชี '$PrintUser' ใหม่เรียบร้อย" -ForegroundColor Green
} else {
    Write-Host "   [INFO] พบบัญชี '$PrintUser' อยู่แล้ว (ข้ามการสร้างใหม่ ไม่เกิด Error)" -ForegroundColor Yellow
}

# เพิ่มเข้ากลุ่ม Administrators (รองรับกรณีอยู่ในกลุ่มอยู่แล้ว)
try {
    $isAdmin = Get-LocalGroupMember -Group "Administrators" -Member $PrintUser -ErrorAction SilentlyContinue
    if (-not $isAdmin) {
        Add-LocalGroupMember -Group "Administrators" -Member $PrintUser -ErrorAction Stop
        Write-Host "   [OK] เพิ่ม '$PrintUser' เข้ากลุ่ม Administrators เรียบร้อย" -ForegroundColor Green
    } else {
        Write-Host "   [INFO] '$PrintUser' อยู่ในกลุ่ม Administrators อยู่แล้ว" -ForegroundColor Yellow
    }
} catch {
    Write-Host "   [WARN] ไม่สามารถเพิ่มเข้ากลุ่ม Administrators: $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "`n[4/4] ตรวจสอบสถานะการแชร์เครื่องพิมพ์ในเครื่อง..." -ForegroundColor Cyan
$printer = Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.ShareName -eq $ShareName }
if ($printer) {
    Write-Host "   [OK] พบเครื่องพิมพ์ที่แชร์แล้ว: $($printer.Name) (Share Name: $($printer.ShareName))" -ForegroundColor Green
} else {
    Write-Host "   [WARN] ยังไม่พบเครื่องพิมพ์ที่ใช้ชื่อแชร์ '$ShareName' กรุณาตรวจสอบใน Printer Properties > Sharing" -ForegroundColor Yellow
}

Write-Host "`n==========================================================================" -ForegroundColor Green
Write-Host "  [สำเร็จ] ตั้งค่าเครื่องแม่ $ServerName เสร็จสมบูรณ์!" -ForegroundColor Green
Write-Host "  Path สำหรับนำไปเชื่อมที่เครื่องลูก Windows 7 : \\$ServerName\$ShareName" -ForegroundColor Yellow
Write-Host "  บัญชีผู้ใช้: $ServerName\$PrintUser | รหัสผ่าน: $PrintPass" -ForegroundColor Magenta
Write-Host "==========================================================================" -ForegroundColor Green
Read-Host "`nกด Enter เพื่อปิดหน้าต่าง..."