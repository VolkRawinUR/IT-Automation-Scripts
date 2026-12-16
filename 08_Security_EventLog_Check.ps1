# ==========================================================
# Script Name : 08_Security_EventLog_Check.ps1
# Description : ตรวจสอบความปลอดภัย การรีโมต การล็อกอินผิดปกติ และบังคับสร้างรีพอร์ต CSV
# ==========================================================

Clear-Host
Add-Type -AssemblyName System.Windows.Forms

# 1. หน้าต่าง Pop-up แจ้งเตือนก่อนทำงาน พร้อมปุ่ม Cancel (No) กันพลาด
$popupMsg = @"
สคริปต์ตรวจสอบความปลอดภัยและประวัติการรีโมต (Security & Remote Audit)

การทำงานของสคริปต์นี้:
  • ดึงข้อมูลระบุตัวตนเครื่อง (Hostname, IP Address, Subnet Mask)
  • ตรวจหาโปรแกรมรีโมตในเครื่อง (AnyDesk, TeamViewer, RustDesk ฯลฯ)
  • ตรวจสอบประวัติการล็อกอินและรีโมตเข้าเครื่อง (RDP / Network)
  • ตรวจจับการพิมพ์รหัสผ่านผิด (Failed Login) และรายชื่อบัญชี Admin
  • ตรวจสอบไฟล์ที่เพิ่งถูกแก้ไขล่าสุดบน Desktop / Documents / Downloads
  • [บังคับบันทึกไฟล์รีพอร์ต .CSV ลงในเครื่องอัตโนมัติ]

กด [Yes] เพื่อเริ่มตรวจสอบและสร้างไฟล์รีพอร์ต
กด [No] หรือกด Enter เพื่อยกเลิก (Cancel)
"@

$confirm = [System.Windows.Forms.MessageBox]::Show(
    $popupMsg,
    "IT SUPPORT - ยืนยันการตรวจสอบความปลอดภัยและสร้างรีพอร์ต",
    [System.Windows.Forms.MessageBoxButtons]::YesNo,
    [System.Windows.Forms.MessageBoxIcon]::Warning,
    [System.Windows.Forms.MessageBoxDefaultButton]::Button2
)

if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
    Write-Host "`n[ยกเลิกการทำงาน - Cancel] ผู้ใช้ยกเลิกการตรวจสอบ ไม่มีการสร้างรีพอร์ตครับ" -ForegroundColor Red
    exit
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "       IT SUPPORT : SECURITY & REMOTE ACCESS AUDIT REPORT         " -ForegroundColor Yellow
Write-Host "==================================================================" -ForegroundColor Cyan

# 2. ดึงข้อมูลระบุตัวตนเครื่อง (Hostname, IP Address, Subnet Mask)
$reportTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$fileStamp  = Get-Date -Format "yyyy-MM-dd_HH-mm"
$hostname   = $env:COMPUTERNAME
$osCaption  = (Get-CimInstance Win32_OperatingSystem).Caption

$netAdapter = Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true -and $_.DefaultIPGateway -ne $null } | Select-Object -First 1
$ipAddress  = if ($netAdapter) { $netAdapter.IPAddress[0] } else { "Unknown" }
$subnetMask = if ($netAdapter) { $netAdapter.IPSubnet[0] } else { "Unknown" }

Write-Host "`n[1] ข้อมูลระบุตัวตนเครื่อง (Machine Identity):" -ForegroundColor Green
Write-Host " -> ชื่อเครื่อง (Hostname) : $hostname" -ForegroundColor White
Write-Host " -> IP Address           : $ipAddress" -ForegroundColor White
Write-Host " -> Subnet Mask          : $subnetMask" -ForegroundColor White
Write-Host " -> ระบบปฏิบัติการ        : $osCaption" -ForegroundColor White

# เตรียมตัวแปรเก็บข้อมูลสำหรับส่งออกเป็นตาราง CSV
$auditRecords = New-Object System.Collections.Generic.List[PSObject]

function Add-AuditRow {
    param($Category, $EventTime, $Account, $Detail, $Note)
    $auditRecords.Add([PSCustomObject]@{
        ReportDate         = $reportTime
        Hostname           = $hostname
        IPAddress          = $ipAddress
        SubnetMask         = $subnetMask
        EventCategory      = $Category
        EventTime          = $EventTime
        AccountName        = $Account
        SourceIP_Or_Detail = $Detail
        Duration_Note      = $Note
    })
}

Add-AuditRow "Machine_Info" $reportTime $env:USERNAME "OS: $osCaption" "ข้อมูลเครื่องที่รันสคริปต์ตรวจสอบ"

# 3. ตรวจสอบโปรแกรมรีโมตในเครื่อง (AnyDesk, TeamViewer, RustDesk ฯลฯ)
Write-Host "`n[2] ตรวจสอบโปรแกรมรีโมตที่ติดตั้งหรือกำลังทำงานอยู่:" -ForegroundColor Magenta
$remoteKeywords = @("AnyDesk", "TeamViewer", "RustDesk", "UltraVNC", "TightVNC", "Chrome Remote Desktop")
$regPaths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
$installedApps = Get-ItemProperty $regPaths -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName }
$foundRemote = $false

foreach ($kw in $remoteKeywords) {
    $matched = $installedApps | Where-Object { $_.DisplayName -like "*$kw*" }
    foreach ($app in $matched) {
        $foundRemote = $true
        $proc = Get-Process | Where-Object { $_.ProcessName -like "*$kw*" }
        $runStatus = if ($proc) { "กำลังทำงานอยู่ (Running)" } else { "ติดตั้งไว้ (ไม่ได้รัน)" }
        Write-Host " [!] พบโปรแกรมรีโมต: $($app.DisplayName) -> $runStatus" -ForegroundColor Magenta
        Add-AuditRow "Remote_Software" $reportTime "System" $app.DisplayName $runStatus
    }
}
if (-not $foundRemote) {
    Write-Host " [OK] ไม่พบโปรแกรมรีโมตบุคคลที่สามติดตั้งในเครื่อง" -ForegroundColor Green
}

# 4. ตรวจสอบรายชื่อบัญชีที่มีสิทธิ์ Admin (Local Administrators)
Write-Host "`n[3] ตรวจสอบรายชื่อบัญชีผู้ดูแลระบบ (Local Administrators):" -ForegroundColor Green
try {
    $admins = Get-LocalGroupMember -Group "Administrators" -ErrorAction Stop
    foreach ($adm in $admins) {
        $localUser = Get-LocalUser -Name ($adm.Name.Split('\')[-1]) -ErrorAction SilentlyContinue
        $state = if ($localUser) { if ($localUser.Enabled) { "Enabled (เปิดใช้งาน)" } else { "Disabled (ปิดอยู่)" } } else { "Domain/System Account" }
        $color = if ($state -like "*Disabled*") { "Red" } else { "Green" }
        Write-Host " -> บัญชี: $($adm.Name) | สถานะ: $state" -ForegroundColor $color
        Add-AuditRow "Admin_Account" $reportTime $adm.Name "Group: Administrators" $state
    }
} catch {
    Write-Host " -> ไม่สามารถดึงรายชื่อกลุ่ม Administrators ได้" -ForegroundColor Yellow
}

# 5. ตรวจสอบประวัติการล็อกอินผิดพลาด (Event ID 4625) และประวัติการรีโมต (Event ID 4624 Type 10/3)
Write-Host "`n[4] ตรวจสอบประวัติการล็อกอินผิดปกติและการรีโมต (Security Logs):" -ForegroundColor Yellow

# 5.1 พิมพ์รหัสผ่านผิด (Event ID 4625)
$failedEvents = Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 10 -ErrorAction SilentlyContinue
if ($failedEvents) {
    foreach ($ev in $failedEvents) {
        $xml = [xml]$ev.ToXml()
        $targetUser = ($xml.Event.EventData.Data | Where-Object { $_.Name -eq 'TargetUserName' }).'#text'
        $srcIP      = ($xml.Event.EventData.Data | Where-Object { $_.Name -eq 'IpAddress' }).'#text'
        $tStr       = $ev.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
        Write-Host " [อันตราย] ล็อกอินผิดพลาด: User '$targetUser' จาก IP: $srcIP เวลา $tStr" -ForegroundColor Red
        Add-AuditRow "Failed_Login" $tStr $targetUser "From IP: $srcIP" "พิมพ์รหัสผ่านผิด (ต้องสงสัย)"
    }
} else {
    Write-Host " [OK] ไม่พบประวัติการล็อกอินผิดพลาด (Failed Login) ล่าสุด" -ForegroundColor Green
}

# 5.2 ประวัติการล็อกอินสำเร็จแบบรีโมต (Logon Type 10 = RDP, Type 3 = Network)
$logonEvents = Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4624} -MaxEvents 50 -ErrorAction SilentlyContinue
$remoteCount = 0
foreach ($ev in $logonEvents) {
    $xml = [xml]$ev.ToXml()
    $logonType  = ($xml.Event.EventData.Data | Where-Object { $_.Name -eq 'LogonType' }).'#text'
    if ($logonType -eq '10' -or $logonType -eq '3') {
        $targetUser = ($xml.Event.EventData.Data | Where-Object { $_.Name -eq 'TargetUserName' }).'#text'
        $srcIP      = ($xml.Event.EventData.Data | Where-Object { $_.Name -eq 'IpAddress' }).'#text'
        if ($srcIP -and $srcIP -ne "-" -and $srcIP -ne "127.0.0.1" -and $targetUser -notlike "*$") {
            $remoteCount++
            if ($remoteCount -le 10) {
                $typeDesc = if ($logonType -eq '10') { "Remote Desktop (RDP)" } else { "Network Share/Access" }
                $tStr     = $ev.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
                Write-Host " [รีโมต] $typeDesc : User '$targetUser' จาก IP: $srcIP เวลา $tStr" -ForegroundColor Yellow
                Add-AuditRow "Remote_Access" $tStr $targetUser "From IP: $srcIP" "ช่องทาง: $typeDesc"
            }
        }
    }
}
if ($remoteCount -eq 0) {
    Write-Host " [OK] ไม่พบประวัติการรีโมตผ่าน RDP หรือ Network จากภายนอกล่าสุด" -ForegroundColor Green
}

# 6. ตรวจสอบไฟล์ที่เพิ่งถูกสร้างหรือแก้ไขล่าสุด (ใน Desktop / Documents / Downloads ภายใน 24 ชม.)
Write-Host "`n[5] ตรวจสอบไฟล์ที่เพิ่งถูกสร้างหรือแก้ไขใน 24 ชั่วโมงล่าสุด:" -ForegroundColor Cyan
$checkFolders = @(
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('MyDocuments'),
    "$env:USERPROFILE\Downloads"
)
$since = (Get-Date).AddHours(-24)
$recentFiles = Get-ChildItem -Path $checkFolders -File -ErrorAction SilentlyContinue | 
               Where-Object { $_.LastWriteTime -gt $since -and $_.Name -notlike "Security_Audit_*" } | 
               Sort-Object LastWriteTime -Descending | Select-Object -First 10

if ($recentFiles) {
    foreach ($f in $recentFiles) {
        $fTime = $f.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
        Write-Host " -> [$fTime] $($f.Name) (ในโฟลเดอร์ $($f.Directory.Name))" -ForegroundColor Yellow
        Add-AuditRow "Recent_File_Mod" $fTime $env:USERNAME $f.FullName "ไฟล์ถูกสร้างหรือแก้ไขล่าสุด"
    }
} else {
    Write-Host " -> ไม่พบไฟล์ที่ถูกแก้ไขใหม่ใน 24 ชั่วโมงที่ผ่านมา" -ForegroundColor Gray
}

# 7. บังคับบันทึกไฟล์รีพอร์ตเป็น CSV (Excel / LibreOffice)
$outputFolder = if ($PSScriptRoot) { $PSScriptRoot } else { [Environment]::GetFolderPath('Desktop') }
$csvPath = "$outputFolder\Security_Audit_${hostname}_${fileStamp}.csv"
$auditRecords | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " [บันทึกสำเร็จ] สร้างไฟล์รีพอร์ตความปลอดภัยเรียบร้อยแล้วที่:" -ForegroundColor Green
Write-Host " -> $csvPath" -ForegroundColor White
Write-Host "==================================================================" -ForegroundColor Cyan

# 8. ถามว่าจะเปิดไฟล์รีพอร์ตดูทันทีเลยไหม (มีตัวเลือก Cancel)
$openChoice = (Read-Host "`nต้องการเปิดไฟล์รีพอร์ตนี้ขึ้นมาดูทันทีหรือไม่? (พิมพ์ Y เพื่อเปิด / กด Enter หรือ X เพื่อปิด)").ToUpper()
if ($openChoice -eq "Y") {
    Invoke-Item $csvPath
}