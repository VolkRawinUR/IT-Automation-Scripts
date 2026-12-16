# ==========================================================
# Script Name : 04_Network_Troubleshoot_Reset.ps1
# Description : ตรวจเช็กจุดเสียของเน็ตเวิร์กทีละขั้น และล้างแคช/ขอ IP ใหม่
# ==========================================================

Clear-Host
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "     IT SUPPORT : NETWORK TROUBLESHOOTER          " -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Cyan

# 1. แสดงข้อมูลการ์ดแลน/Wi-Fi ที่กำลังเชื่อมต่ออยู่
Write-Host "`n[1] สถานะการ์ดเครือข่าย (Active Network Adapter)" -ForegroundColor Green
$adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
if ($adapters) {
    $adapters | Select-Object Name, InterfaceDescription, LinkSpeed | Format-Table -AutoSize
} else {
    Write-Host " -> ไม่พบการเชื่อมต่อสาย LAN หรือ Wi-Fi! กรุณาเช็กสายหรือเปิด Wi-Fi" -ForegroundColor Red
}

# 2. ตรวจสอบ IP Address และ Default Gateway
Write-Host "[2] ทดสอบการเชื่อมต่อทีละขั้นตอน (Step-by-Step Check)" -ForegroundColor Green
$netConfig = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null } | Select-Object -First 1

if ($netConfig) {
    $myIP = $netConfig.IPv4Address.IPAddress
    $gateway = $netConfig.IPv4DefaultGateway.NextHop
    Write-Host " -> IP เครื่องของคุณ   : $myIP"
    Write-Host " -> Default Gateway : $gateway"

    # เช็ก Ping ไปหา Gateway (เราเตอร์/สวิตช์หลัก)
    $pingGW = Test-Connection -ComputerName $gateway -Count 2 -Quiet
    Write-Host " -> ติดต่อ Gateway  : $(if($pingGW){'ปกติ (OK)'}else{'ล้มเหลว (ติดต่อเราเตอร์ไม่ได้)'})" -ForegroundColor $(if($pingGW){'White'}else{'Red'})

    # เช็ก Ping ออกอินเทอร์เน็ต (Google DNS 8.8.8.8)
    $pingNet = Test-Connection -ComputerName 8.8.8.8 -Count 2 -Quiet
    Write-Host " -> ออกอินเทอร์เน็ต   : $(if($pingNet){'ปกติ (OK)'}else{'ล้มเหลว (ออกเน็ตไม่ได้)'})" -ForegroundColor $(if($pingNet){'White'}else{'Red'})

    # เช็กการแปลงชื่อโดเมน (DNS Resolution)
    $dnsTest = Resolve-DnsName -Name "google.com" -ErrorAction SilentlyContinue
    Write-Host " -> ระบบ DNS        : $(if($dnsTest){'ปกติ (OK)'}else{'ล้มเหลว (DNS มีปัญหา)'})" -ForegroundColor $(if($dnsTest){'White'}else{'Red'})
} else {
    Write-Host " -> เครื่องยังไม่ได้รับ IP Address จากเราเตอร์ (DHCP)" -ForegroundColor Red
}

# 3. เมนูทางเลือกสำหรับรีเซ็ตค่าเครือข่าย (Flush DNS & Renew IP)
Write-Host "`n==================================================" -ForegroundColor Cyan
$choice = Read-Host "ต้องการล้างแคช DNS และขอรับ IP ใหม่ (Renew IP) หรือไม่? (พิมพ์ Y เพื่อทำ / กด Enter เพื่อข้าม)"

if ($choice -eq 'Y' -or $choice -eq 'y') {
    Write-Host "`nกำลังล้างแคช DNS และรีเฟรชการเชื่อมต่อเครือข่าย..." -ForegroundColor Yellow
    ipconfig /flushdns | Out-Null
    Write-Host " -> ล้าง DNS Cache เรียบร้อย (OK)" -ForegroundColor Green
    
    ipconfig /release | Out-Null
    ipconfig /renew | Out-Null
    Write-Host " -> ขอรับ IP Address ใหม่เรียบร้อย (OK)" -ForegroundColor Green
    
    netsh winsock reset | Out-Null
    Write-Host " -> รีเซ็ต Winsock Catalog เรียบร้อย (OK)" -ForegroundColor Green
    Write-Host "`nดำเนินการเสร็จสิ้น! (หากยังพบปัญหา แนะนำให้รีสตาร์ทเครื่อง 1 ครั้ง)" -ForegroundColor Cyan
} else {
    Write-Host "`nข้ามการรีเซ็ตเครือข่าย จบการทำงานครับ" -ForegroundColor Gray
}