# ==========================================================
# Script Name : 07_Service_Auto_Monitor.ps1
# Description : ตรวจเช็กโหมด Service (4 สี) และซ่อมระบบ Wi-Fi / เน็ตเวิร์ก / ปริ้นเตอร์ในตัว
# ==========================================================

Clear-Host
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   IT SUPPORT : SERVICE MONITOR & AUTO-FIX (WI-FI/PRINT)  " -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. รายชื่อ Service สำคัญ (Wi-Fi, เน็ตเวิร์ก, เครื่องปริ้นเตอร์)
$servicesToCheck = @(
    @{ Name = "WlanSvc";           Desc = "WLAN AutoConfig (ระบบเชื่อมต่อ Wi-Fi)" },
    @{ Name = "Dhcp";              Desc = "DHCP Client (ระบบรับเลข IP จากเราเตอร์)" },
    @{ Name = "Dnscache";          Desc = "DNS Client (ระบบแปลงชื่อเว็บไซต์)" },
    @{ Name = "LanmanWorkstation"; Desc = "Workstation (ระบบแชร์ไฟล์ / ปริ้นเตอร์ผ่าน LAN)" },
    @{ Name = "Spooler";           Desc = "Print Spooler (ระบบจัดการคิวเครื่องพิมพ์)" }
)

Write-Host "`n[1] ผลการตรวจสอบสถานะและโหมดการทำงาน (Startup Type):" -ForegroundColor White
Write-Host "----------------------------------------------------------" -ForegroundColor DarkGray

foreach ($item in $servicesToCheck) {
    $svc = Get-Service -Name $item.Name -ErrorAction SilentlyContinue
    
    if ($null -eq $svc) {
        Write-Host " [ไม่พบ] $($item.Desc)" -ForegroundColor Gray
        continue
    }

    $mode = $svc.StartType   # Automatic, Manual, Disabled
    $status = $svc.Status    # Running, Stopped

    # กำหนดรหัส 4 สีตามสถานะและโหมดการทำงาน
    if ($status -eq "Stopped" -and $mode -eq "Automatic") {
        $color = "Red"       # สีแดง = ควรเปิดอัตโนมัติแต่แอบดับ (ต้องซ่อม!)
    } elseif ($mode -eq "Disabled") {
        $color = "Magenta"   # สีม่วง = ถูกปิดตายถาวร (ต้องปลดล็อก!)
    } elseif ($mode -eq "Manual") {
        $color = "Yellow"    # สีเหลือง = โหมด Manual (ปกติจะพักไว้)
    } else {
        $color = "Green"     # สีเขียว = Automatic และ Running ปกติ
    }

    Write-Host (" [{0,-7}] โหมด: {1,-9} | {2}" -f $status, $mode, $item.Desc) -ForegroundColor $color
}

Write-Host "----------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "คำอธิบายสี: " -NoNewline
Write-Host "เขียว=ปกติ  " -ForegroundColor Green -NoNewline
Write-Host "เหลือง=Manual  " -ForegroundColor Yellow -NoNewline
Write-Host "ม่วง=Disabled(ปิดตาย)  " -ForegroundColor Magenta -NoNewline
Write-Host "แดง=Stopped(ดับ)" -ForegroundColor Red

# 2. เมนูเลือกดำเนินการแก้ไข (มีปุ่ม Cancel สีแดงกันพลาด)
Write-Host "`n[2] เลือกโหมดการซ่อมแซมและแก้ไขปัญหา:" -ForegroundColor White
Write-Host "  [1] ซ่อมอัตโนมัติ (ปลดล็อก Disabled -> Automatic และเปิดตัวที่ดับ)" -ForegroundColor Green
Write-Host "  [2] ล้างคิวปริ้นเตอร์ค้าง + รีสตาร์ทระบบ Wi-Fi และ IP ใหม่ทั้งหมด" -ForegroundColor Yellow
Write-Host "  [X] ยกเลิกการทำงาน (Cancel)" -ForegroundColor Red

$choice = (Read-Host "`nพิมพ์ตัวเลือก [1], [2] หรือ [X] เพื่อยกเลิก แล้วกด Enter").ToUpper()

if ($choice -eq "X" -or $choice -eq "") {
    Write-Host "`n[ยกเลิกการทำงาน] ปิดการทำงานเรียบร้อย ไม่มีการแก้ไขระบบใดๆ ครับ" -ForegroundColor Red
    exit
} elseif ($choice -eq "1") {
    Write-Host "`nกำลังตรวจสอบและปลุกระบบที่ถูกปิดหรือดับอยู่..." -ForegroundColor Green
    foreach ($item in $servicesToCheck) {
        $svc = Get-Service -Name $item.Name -ErrorAction SilentlyContinue
        if ($svc) {
            if ($svc.StartType -eq "Disabled") {
                Write-Host " -> ปลดล็อก $($item.Name) จาก Disabled เป็น Automatic..." -ForegroundColor Magenta
                Set-Service -Name $item.Name -StartupType Automatic
            }
            if ($svc.Status -ne "Running") {
                Write-Host " -> กำลังสั่งเปิด $($item.Name)..." -ForegroundColor Yellow
                Start-Service -Name $item.Name -ErrorAction SilentlyContinue
            }
        }
    }
    Write-Host "`nซ่อมแซมและปลุกระบบเรียบร้อยแล้วครับ!" -ForegroundColor Green
} elseif ($choice -eq "2") {
    Write-Host "`nกำลังล้างคิวงานปริ้นที่ค้าง และรีเฟรชระบบ Wi-Fi / IP..." -ForegroundColor Yellow
    
    # หยุด Spooler -> ลบไฟล์ค้างในโฟลเดอร์ PRINTERS -> เปิด Spooler ใหม่
    Stop-Service -Name "Spooler" -Force -ErrorAction SilentlyContinue
    Remove-Item -Path "C:\Windows\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
    Start-Service -Name "Spooler" -ErrorAction SilentlyContinue
    Write-Host " -> ล้างคิวปริ้นเตอร์ที่ค้างและรีสตาร์ท Print Spooler สำเร็จ!" -ForegroundColor Green

    # รีสตาร์ทระบบ Wi-Fi และ DHCP
    Restart-Service -Name "Dhcp" -Force -ErrorAction SilentlyContinue
    Restart-Service -Name "WlanSvc" -Force -ErrorAction SilentlyContinue
    Write-Host " -> รีสตาร์ทระบบ Wi-Fi และ DHCP Client เรียบร้อย!" -ForegroundColor Green
} else {
    Write-Host "`n[Error] ตัวเลือกไม่ถูกต้อง ยกเลิกการทำงานครับ" -ForegroundColor Red
}

Write-Host "`n==========================================================" -ForegroundColor Cyan