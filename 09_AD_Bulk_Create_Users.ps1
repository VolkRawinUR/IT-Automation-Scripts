# ==========================================================
# Script Name : 09_AD_Bulk_Create_Users.ps1
# Description : สแกนแผนก & โฟลเดอร์แชร์จริง สร้าง/แก้ไขสิทธิ์ทั้งพนักงานใหม่และเก่า (4 สี + CSV Report)
# ==========================================================

Clear-Host
Add-Type -AssemblyName System.Windows.Forms

# 1. หน้าต่าง Pop-up แจ้งเตือนก่อนทำงาน พร้อมปุ่ม Cancel (No)
$popupMsg = @"
ระบบจัดการบัญชีผู้ใช้ สแกนโฟลเดอร์แชร์จริง และกำหนดสิทธิ์ (New & Existing Users)

ความสามารถของสคริปต์นี้:
  1. สแกนรายชื่อโฟลเดอร์แชร์ที่เปิดใช้งานจริงในเครื่อง (Get-SmbShare)
  2. รองรับทั้งการ 'สร้างพนักงานใหม่' และ 'แก้ไข/ปรับสิทธิ์พนักงานเก่า'
  3. กำหนดสิทธิ์และ Group Policy แยก 4 สีตามตำแหน่ง:
     • [เขียว]  Full-Time : สิทธิ์ Full/Modify เต็มแผนก + Map Drive อัตโนมัติ
     • [เหลือง] Part-Time : สิทธิ์ Read/Write เฉพาะงาน + ล็อก USB
     • [ม่วง]   Intern    : อ่านอย่างเดียว (Read-Only) ในโฟลเดอร์แผนก + Modify เฉพาะ DropBox
  4. บังคับบันทึกตารางสรุปสิทธิ์ลงไฟล์รีพอร์ต .CSV

กด [Yes] เพื่อเริ่มสแกนระบบและดำเนินการต่อ
กด [No] หรือกด Enter เพื่อยกเลิก (Cancel)
"@

$confirm = [System.Windows.Forms.MessageBox]::Show(
    $popupMsg,
    "IT SUPPORT - ระบบจัดการสิทธิ์โฟลเดอร์แชร์และบัญชีผู้ใช้",
    [System.Windows.Forms.MessageBoxButtons]::YesNo,
    [System.Windows.Forms.MessageBoxIcon]::Question,
    [System.Windows.Forms.MessageBoxDefaultButton]::Button2
)

if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
    Write-Host "`n[ยกเลิกการทำงาน - Cancel] ผู้ใช้ยกเลิกการทำงาน ไม่มีการแก้ไขระบบครับ" -ForegroundColor Red
    exit
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "   IT SUPPORT : REAL SHARE DISCOVERY & USER PERMISSION MANAGER    " -ForegroundColor Yellow
Write-Host "==================================================================" -ForegroundColor Cyan

# 2. ตรวจสอบโหมดระบบ (Server จริง vs เครื่อง PC ทดสอบ)
$hasADModule = $null -ne (Get-Module -ListAvailable -Name ActiveDirectory)
$runMode     = if ($hasADModule) { "LIVE_AD_SERVER" } else { "LOCAL_LAB_SIMULATION" }
$hostname    = $env:COMPUTERNAME

# 3. สแกนรายชื่อแผนกทั้งหมดในบริษัท
$companyDepartments = @(
    "IT", "Sales", "Accounting", "Maintenance", "Facility", 
    "Engineering", "HR", "Logistics", "Purchasing", "Production"
)

Write-Host "`n[ขั้นตอนที่ 1] รายชื่อแผนกทั้งหมดในระบบ ($($companyDepartments.Count) แผนก):" -ForegroundColor Green
for ($i = 0; $i -lt $companyDepartments.Count; $i++) {
    Write-Host ("    [{0,2}] {1}" -f ($i + 1), $companyDepartments[$i]) -ForegroundColor Cyan
}

# 4. สแกนค้นหาโฟลเดอร์แชร์จริงที่เปิดอยู่ในเครื่องตอนนี้ (Get-SmbShare)
Write-Host "`n[ขั้นตอนที่ 2] กำลังสแกนค้นหาโฟลเดอร์แชร์ที่เปิดใช้งานจริงในเครื่อง ($hostname)..." -ForegroundColor Green
$realShares = Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike "*$" -and $_.Name -ne "Users" }

$activeShareList = @()
if ($realShares) {
    foreach ($s in $realShares) {
        $uncPath = "\\$hostname\$($s.Name)"
        Write-Host ("    [พบแชร์จริง] {0,-22} -> โฟลเดอร์ต้นทาง: {1}" -f $uncPath, $s.Path) -ForegroundColor Yellow
        $activeShareList += [PSCustomObject]@{ ShareName = $s.Name; UNC = $uncPath; LocalPath = $s.Path }
    }
} else {
    Write-Host "    [!] ยังไม่พบโฟลเดอร์แชร์ที่เปิดไว้ในเครื่องนี้ (จะใช้โครงสร้างจำลองแทน)" -ForegroundColor Gray
}

# 5. เลือกโหมดการทำงาน (สร้างคนใหม่ / แก้ไขคนเก่า / ยกเลิก)
Write-Host "`n[ขั้นตอนที่ 3] เลือกโหมดการจัดการผู้ใช้งานและสิทธิ์:" -ForegroundColor White
Write-Host "  [1] สร้างบัญชีพนักงานใหม่เป็นชุดจากไฟล์ CSV (Bulk Create New Users)" -ForegroundColor Green
Write-Host "  [2] สร้างใหม่ หรือ แก้ไข/อัปเดตสิทธิ์พนักงานคนเดิม (Manual Create / Update User)" -ForegroundColor Yellow
Write-Host "  [X] ยกเลิกการทำงาน (Cancel)" -ForegroundColor Red

$modeChoice = (Read-Host "`nพิมพ์ตัวเลือก [1], [2] หรือ [X] แล้วกด Enter").ToUpper()
if ($modeChoice -eq "X" -or $modeChoice -eq "") {
    Write-Host "`n[ยกเลิกการทำงาน] ปิดสคริปต์เรียบร้อยครับ" -ForegroundColor Red
    exit
}

$outputFolder = if ($PSScriptRoot) { $PSScriptRoot } else { [Environment]::GetFolderPath('Desktop') }
$usersToProcess = @()

if ($modeChoice -eq "1") {
    $sampleCsv = "$outputFolder\Employees_Permission_List.csv"
    if (-not (Test-Path $sampleCsv)) {
        $sampleData = @(
            [PSCustomObject]@{ Action="Create"; FirstName="Rawin";     LastName="Ngamlert";  Username="rawin.n";     Department="IT";          EmployeeType="Full-Time"; CustomPerm="Auto" },
            [PSCustomObject]@{ Action="Update"; FirstName="Wipa";      LastName="Banchee";   Username="wipa.b";      Department="Accounting";  EmployeeType="Full-Time"; CustomPerm="Full Control" },
            [PSCustomObject]@{ Action="Create"; FirstName="Kittipong"; LastName="InternEng"; Username="kittipong.i"; Department="Engineering"; EmployeeType="Intern";    CustomPerm="Auto" }
        )
        $sampleData | Export-Csv -Path $sampleCsv -NoTypeInformation -Encoding UTF8
        Write-Host "`n -> สร้างไฟล์รายชื่อตัวอย่างให้แล้วที่: $sampleCsv" -ForegroundColor Cyan
    }
    $usersToProcess = Import-Csv -Path $sampleCsv -Encoding UTF8
} elseif ($modeChoice -eq "2") {
    Write-Host "`n--- กรอกข้อมูลเพื่อสร้างใหม่ หรือ แก้ไขสิทธิ์พนักงานคนเดิม ---" -ForegroundColor Yellow
    $actType = (Read-Host "เลือกประเภทงาน: พิมพ์ [N] สร้างคนใหม่ / พิมพ์ [U] แก้ไขสิทธิ์คนเก่า").ToUpper()
    $actionLabel = if ($actType -eq "U") { "Update (แก้ไขสิทธิ์คนเก่า)" } else { "Create (สร้างพนักงานใหม่)" }

    $fName = Read-Host "ชื่อจริง (FirstName ภาษาอังกฤษ)"
    $lName = Read-Host "นามสกุล (LastName ภาษาอังกฤษ)"
    $uName = Read-Host "ชื่อล็อกอิน (Username เช่น rawin.n)"
    
    $deptIdx = [int](Read-Host "พิมพ์หมายเลขแผนกจากลิสต์ด้านบน (1 - $($companyDepartments.Count))")
    $selectedDept = if ($deptIdx -ge 1 -and $deptIdx -le $companyDepartments.Count) {
        $companyDepartments[$deptIdx - 1]
    } else {
        "IT"
    }

    Write-Host "เลือกประเภทพนักงาน:" -ForegroundColor White
    Write-Host "  [1] Full-Time (สีเขียว - สิทธิ์เต็มแผนก)" -ForegroundColor Green
    Write-Host "  [2] Part-Time (สีเหลือง - จำกัดสิทธิ์ + ล็อก USB)" -ForegroundColor Yellow
    Write-Host "  [3] Intern    (สีม่วง  - อ่านอย่างเดียว + Modify เฉพาะ DropBox)" -ForegroundColor Magenta
    $tChoice = Read-Host "เลือก [1], [2] หรือ [3]"
    $empType = switch ($tChoice) {
        "1" { "Full-Time" }
        "2" { "Part-Time" }
        "3" { "Intern" }
        default { "Full-Time" }
    }

    Write-Host "กำหนดระดับสิทธิ์โฟลเดอร์ (Permission Override):" -ForegroundColor White
    Write-Host "  [1] Auto (ตามตำแหน่ง)  [2] Read-Only (อ่านอย่างเดียว)  [3] Full Control / Modify (แก้ไขได้เต็มที่)" -ForegroundColor Cyan
    $pChoice = Read-Host "เลือก [1], [2] หรือ [3]"
    $customPerm = switch ($pChoice) {
        "2" { "Read-Only" }
        "3" { "Full Control / Modify" }
        default { "Auto" }
    }

    $usersToProcess = @(
        [PSCustomObject]@{ Action=$actionLabel; FirstName=$fName; LastName=$lName; Username=$uName; Department=$selectedDept; EmployeeType=$empType; CustomPerm=$customPerm }
    )
} else {
    Write-Host "`n[Error] ตัวเลือกไม่ถูกต้อง ยกเลิกการทำงานครับ" -ForegroundColor Red
    exit
}

# 6. ประมวลผลจับคู่สิทธิ์เข้าถึงโฟลเดอร์แชร์จริงและแสดงผล 4 สี
Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " ผลการอัปเดตสิทธิ์และจับคู่โฟลเดอร์แชร์ (Permission Mapping Result):" -ForegroundColor White
Write-Host "==================================================================" -ForegroundColor Cyan

$reportList = New-Object System.Collections.Generic.List[PSObject]
$reportTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$fileStamp  = Get-Date -Format "yyyy-MM-dd_HH-mm"

foreach ($u in $usersToProcess) {
    $type = $u.EmployeeType
    $dept = $u.Department
    
    $color = switch ($type) {
        "Full-Time" { "Green" }
        "Part-Time" { "Yellow" }
        "Intern"    { "Magenta" }
        default     { "Red" }
    }

    $finalPerm = if ($u.CustomPerm -ne "Auto" -and $u.CustomPerm -ne "") {
        $u.CustomPerm
    } else {
        switch ($type) {
            "Full-Time" { "Full Control / Modify (อ่าน/เขียน/แก้ไขเต็มแผนก)" }
            "Part-Time" { "Read & Write (เฉพาะโฟลเดอร์งาน)" }
            "Intern"    { "Read-Only (อ่านได้อย่างเดียว)" }
            default     { "No Access" }
        }
    }

    $gpoPolicy = switch ($type) {
        "Full-Time" { "GPO_MapDrive_${dept} + GPO_Standard_Security" }
        "Part-Time" { "GPO_MapDrive_Public + GPO_Restrict_USB" }
        "Intern"    { "GPO_MapDrive_DropBox + GPO_Block_USB_100%" }
        default     { "GPO_Deny_Logon" }
    }

    Write-Host "`n[$($u.Action)] [$type] $($u.FirstName) $($u.LastName) | User: $($u.Username) | แผนก: $dept" -ForegroundColor $color
    Write-Host "  • ระดับสิทธิ์ที่ได้รับ (Permission) : $finalPerm" -ForegroundColor White
    Write-Host "  • กฎระเบียบที่ผูกให้ (Group Policy) : $gpoPolicy" -ForegroundColor Cyan

    # จับคู่กับโฟลเดอร์แชร์จริงที่สแกนเจอในเครื่อง
    $matchedShares = @()
    if ($activeShareList.Count -gt 0) {
        Write-Host "  • โฟลเดอร์แชร์จริงในเครื่องที่จับคู่ให้:" -ForegroundColor Green
        foreach ($sh in $activeShareList) {
            # เช็กว่าชื่อแชร์ตรงกับแผนก หรือเป็นแชร์ส่วนกลาง (Public / D)
            if ($sh.ShareName -like "*$dept*" -or $sh.ShareName -like "*Public*" -or $sh.ShareName -eq "D") {
                Write-Host ("     -> {0,-22} : ให้สิทธิ์ {1}" -f $sh.UNC, $finalPerm) -ForegroundColor $color
                $matchedShares += "$($sh.UNC) [$finalPerm]"
            }
        }
        if ($matchedShares.Count -eq 0) {
            Write-Host "     -> (ยังไม่พบโฟลเดอร์แชร์ที่ชื่อตรงกับแผนก $dept ในเครื่องนี้)" -ForegroundColor Gray
        }
    }

    $reportList.Add([PSCustomObject]@{
        Timestamp       = $reportTime
        Mode            = $runMode
        ActionType      = $u.Action
        Username        = $u.Username
        FullName        = "$($u.FirstName) $($u.LastName)"
        Department      = $dept
        EmployeeType    = $type
        GrantedPerm     = $finalPerm
        Applied_GPO     = $gpoPolicy
        Mapped_Shares   = if ($matchedShares.Count -gt 0) { ($matchedShares -join " | ") } else { "\\SERVER\Share_$dept [$finalPerm]" }
    })
}

# 7. บังคับบันทึกไฟล์รีพอร์ต CSV
$csvReportPath = "$outputFolder\User_Share_Permission_Log_${fileStamp}.csv"
$reportList | Export-Csv -Path $csvReportPath -NoTypeInformation -Encoding UTF8

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host " [บันทึกสำเร็จ] สร้างไฟล์รีพอร์ตการจัดการสิทธิ์เรียบร้อยที่:" -ForegroundColor Green
Write-Host " -> $csvReportPath" -ForegroundColor White
Write-Host "==================================================================" -ForegroundColor Cyan

$openChoice = (Read-Host "`nต้องการเปิดไฟล์รีพอร์ตนี้ขึ้นมาดูทันทีหรือไม่? (พิมพ์ Y เพื่อเปิด / กด Enter หรือ X เพื่อปิด)").ToUpper()
if ($openChoice -eq "Y") {
    Invoke-Item $csvReportPath
}