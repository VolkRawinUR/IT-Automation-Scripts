# ==========================================================
# Script Name : 01_System_Health_Check.ps1
# Description : ตรวจสอบสเปกเครื่อง พื้นที่ดิสก์ และสถานะเน็ตเวิร์ก
# ==========================================================

Clear-Host
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "       IT SUPPORT : SYSTEM HEALTH CHECK           " -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan

# 1. ดึงข้อมูลระบบปฏิบัติการและฮาร์ดแวร์
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$cpu = Get-CimInstance Win32_Processor
$bios = Get-CimInstance Win32_BIOS

Write-Host "`n[1] ข้อมูลเครื่องและฮาร์ดแวร์" -ForegroundColor Green
Write-Host "ชื่อเครื่อง (Hostname) : $($cs.Name)"
Write-Host "รุ่น/ยี่ห้อ (Model)   : $($cs.Manufacturer) $($cs.Model)"
Write-Host "Serial Number        : $($bios.SerialNumber)"
Write-Host "ระบบปฏิบัติการ (OS)   : $($os.Caption) ($($os.OSArchitecture))"
Write-Host "หน่วยประมวลผล (CPU)  : $($cpu.Name)"
Write-Host "หน่วยความจำ (RAM)    : $([math]::Round($cs.TotalPhysicalMemory / 1GB, 2)) GB"

# 2. ตรวจสอบพื้นที่ฮาร์ดดิสก์ (เฉพาะไดรฟ์ในเครื่อง)
Write-Host "`n[2] พื้นที่จัดเก็บข้อมูล (Disk Space)" -ForegroundColor Green
Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
    $freeGB = [math]::Round($_.FreeSpace / 1GB, 2)
    $totalGB = [math]::Round($_.Size / 1GB, 2)
    $percentFree = [math]::Round(($_.FreeSpace / $_.Size) * 100, 1)
    Write-Host "Drive $($_.DeviceID) ว่าง $freeGB GB / $totalGB GB (เหลือพื้นที่ $percentFree%)"
}

# 3. ตรวจสอบสถานะการเชื่อมต่ออินเทอร์เน็ตและ DNS
Write-Host "`n[3] ตรวจสอบเครือข่าย (Network & DNS)" -ForegroundColor Green
$ipAddress = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -notlike "*Loopback*" -and $_.IPAddress -notlike "169.254.*" } | Select-Object -First 1).IPAddress
$pingGoogle = Test-Connection -ComputerName 8.8.8.8 -Count 2 -Quiet
$dnsCheck = Resolve-DnsName -Name "google.com" -ErrorAction SilentlyContinue

Write-Host "IP Address ปัจจุบัน   : $ipAddress"
Write-Host "Ping Internet (8.8.8.8): $(if($pingGoogle){'ปกติ (Connected)'}else{'ขัดข้อง (Disconnected)'})"
Write-Host "การแปลงชื่อโดเมน (DNS) : $(if($dnsCheck){'ปกติ (OK)'}else{'ขัดข้อง (Failed)'})"

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host "ตรวจสอบเสร็จสิ้น!" -ForegroundColor Yellow