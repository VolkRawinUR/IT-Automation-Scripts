# ==========================================================
# Script Name : 10_IT_Support_Master_Menu.ps1
# Description : ศูนย์บัญชาการ IT Support (15 เครื่องมือ) สแกนอาการแยก 4 สี + ไล่ซ่อมทีละจุด + รีพอร์ต CSV
# ==========================================================

Add-Type -AssemblyName System.Windows.Forms
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { "D:\IT-Automation-Scripts" }
$hostname  = $env:COMPUTERNAME

# ฟังก์ชันสแกนสุขภาพระบบและเครือข่ายทั้ง 15 หัวข้อ
function Invoke-SmartSystemTriage {
    Clear-Host
    Write-Host "==========================================================================" -ForegroundColor Cyan
    Write-Host "      VOLKGAARD TECH : SMART DIAGNOSTIC & REPAIR TOOLKIT (15 TOOLS)       " -ForegroundColor Yellow
    Write-Host "==========================================================================" -ForegroundColor Cyan
    Write-Host " เครื่อง: $hostname | ผู้ใช้: $env:USERNAME | โฟลเดอร์: $scriptDir" -ForegroundColor Gray
    Write-Host " [กำลังสแกนสุขภาพเครื่องและเครือข่ายอัตโนมัติ... กรุณารอสักครู่]" -ForegroundColor DarkCyan

    $results = @()

    # [01] System Health (CPU / RAM / Disk C:)
    $cpuLoad = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
    $osInfo  = Get-CimInstance Win32_OperatingSystem
    $ramUsedPct = [math]::Round((($osInfo.TotalVisibleMemorySize - $osInfo.FreePhysicalMemory) / $osInfo.TotalVisibleMemorySize) * 100, 0)
    $diskC   = Get-PSDrive C
    $freeGB  = [math]::Round($diskC.Free / 1GB, 1)
    $st01    = if ($freeGB -lt 15 -or $ramUsedPct -gt 90) { "Red" } elseif ($freeGB -lt 30 -or $ramUsedPct -gt 80) { "Yellow" } else { "Green" }
    $msg01   = "CPU ${cpuLoad}%, RAM ${ramUsedPct}%, Drive C: ว่าง ${freeGB} GB"
    $results += [PSCustomObject]@{ Id=1; Name="System Health Check"; Status=$st01; Detail=$msg01; Script="01_System_Health_Check.ps1"; Type="External" }

    # [02] Temp & Junk Files
    $tempSize = 0
    $tempFiles = Get-ChildItem -Path $env:TEMP -Recurse -Force -ErrorAction SilentlyContinue
    if ($tempFiles) { $tempSize = [math]::Round(($tempFiles | Measure-Object -Property Length -Sum).Sum / 1MB, 0) }
    $st02  = if ($tempSize -gt 1024) { "Yellow" } else { "Green" }
    $msg02 = if ($st02 -eq "Yellow") { "พบไฟล์ขยะสะสม ${tempSize} MB (แนะนำให้ล้างเพื่อความเร็ว)" } else { "ปกติ (ไฟล์ขยะสะสม ${tempSize} MB)" }
    $results += [PSCustomObject]@{ Id=2; Name="Temp & Junk Cleaner"; Status=$st02; Detail=$msg02; Script="02_Temp_File_Cleaner.ps1"; Type="External" }

    # [03] Software Audit
    $results += [PSCustomObject]@{ Id=3; Name="Installed Software Audit"; Status="Green"; Detail="พร้อมดึงรายชื่อโปรแกรมส่งออก CSV"; Script="03_Installed_Software_Audit.ps1"; Type="External" }

    # [04] Network & DNS
    $pingOk = Test-Connection -ComputerName "8.8.8.8" -Count 1 -Quiet -ErrorAction SilentlyContinue
    $st04   = if (-not $pingOk) { "Red" } else { "Green" }
    $msg04  = if ($pingOk) { "เชื่อมต่ออินเทอร์เน็ตปกติ (Ping 8.8.8.8 สำเร็จ)" } else { "พบปัญหา! ไม่สามารถออกอินเทอร์เน็ตได้ (Ping ล้มเหลว)" }
    $results += [PSCustomObject]@{ Id=4; Name="Network & DNS Reset"; Status=$st04; Detail=$msg04; Script="04_Network_Troubleshooter.ps1"; Type="External" }

    # [05] Auto Install Apps
    $hasWinget = $null -ne (Get-Command winget -ErrorAction SilentlyContinue)
    $st05  = if ($hasWinget) { "Green" } else { "Yellow" }
    $msg05 = if ($hasWinget) { "Winget พร้อมติดตั้งโปรแกรมอัตโนมัติ" } else { "ไม่พบคำสั่ง Winget ในเครื่องนี้" }
    $results += [PSCustomObject]@{ Id=5; Name="Auto Install Essential Apps"; Status=$st05; Detail=$msg05; Script="05_Auto_Install_Apps.ps1"; Type="External" }

    # [06] Auto Backup
    $backupDrives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Name -ne "C" -and $_.Free -gt 0 }
    $st06  = if ($backupDrives) { "Green" } else { "Yellow" }
    $msg06 = if ($backupDrives) { "พบไดรฟ์สำรองพร้อมใช้งาน ($($backupDrives.Name -join ', '))" } else { "ไม่พบไดรฟ์สำรองอื่นนอกจาก Drive C:" }
    $results += [PSCustomObject]@{ Id=6; Name="Smart Folder Auto-Backup"; Status=$st06; Detail=$msg06; Script="06_Auto_Backup_Folder.ps1"; Type="External" }

    # [07] Critical Services (Spooler, WlanSvc, Dhcp, Dnscache)
    $critSvcs = @("Spooler", "Dhcp", "Dnscache")
    $stoppedSvcs = @()
    foreach ($sName in $critSvcs) {
        $svc = Get-Service -Name $sName -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -ne "Running") { $stoppedSvcs += $sName }
    }
    $st07  = if ($stoppedSvcs.Count -gt 0) { "Red" } else { "Green" }
    $msg07 = if ($stoppedSvcs.Count -gt 0) { "พบปัญหา! Service หยุดทำงาน: $($stoppedSvcs -join ', ')" } else { "Service หลัก (Spooler, DHCP, DNS) ทำงานปกติ" }
    $results += [PSCustomObject]@{ Id=7; Name="Critical Service Monitor"; Status=$st07; Detail=$msg07; Script="07_Service_Auto_Monitor.ps1"; Type="External" }

    # [08] Security EventLog Check
    $results += [PSCustomObject]@{ Id=8; Name="Security & Remote Audit"; Status="Green"; Detail="พร้อมตรวจสอบบัญชี Admin และ Log รีโมต (CSV)"; Script="08_Security_EventLog_Check.ps1"; Type="External" }

    # [09] AD & Share Permissions
    $shares = Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike "*$" -and $_.Name -ne "Users" }
    $msg09  = "ตรวจพบโฟลเดอร์แชร์ในเครื่อง $($shares.Count) รายการ พร้อมจัดการสิทธิ์"
    $results += [PSCustomObject]@{ Id=9; Name="AD & Share Permission Mgr"; Status="Green"; Detail=$msg09; Script="09_AD_Bulk_Create_Users.ps1"; Type="External" }

    # [10] Windows System Files (SFC & DISM)
    $results += [PSCustomObject]@{ Id=10; Name="Windows System Repair (SFC)"; Status="Green"; Detail="พร้อมสแกนซ่อมแซมไฟล์ระบบ Windows (SFC/DISM)"; Script="BUILTIN_10"; Type="BuiltIn" }

    # [11] Windows Update Service Check
    $wuSvc = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue
    $st11  = if ($wuSvc -and $wuSvc.Status -eq "Stopped" -and $wuSvc.StartType -eq "Disabled") { "Yellow" } else { "Green" }
    $msg11 = if ($st11 -eq "Yellow") { "Windows Update ถูกปิดใช้งาน (Disabled)" } else { "ระบบ Windows Update พร้อมทำงานปกติ" }
    $results += [PSCustomObject]@{ Id=11; Name="Windows Update Reset"; Status=$st11; Detail=$msg11; Script="BUILTIN_11"; Type="BuiltIn" }

    # [12] Network Drive Mapping (Magenta = Config/Mapping)
    $mappedDrives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.DisplayRoot -like "\\*" }
    $st12  = if ($mappedDrives) { "Green" } else { "Magenta" }
    $msg12 = if ($mappedDrives) { "เชื่อมต่อ Network Drive แล้ว ($($mappedDrives.Name -join ', '))" } else { "ยังไม่ได้เชื่อมต่อ Network Drive กลาง (สามารถกดตั้งค่าได้)" }
    $results += [PSCustomObject]@{ Id=12; Name="Network Drive Connector"; Status=$st12; Detail=$msg12; Script="BUILTIN_12"; Type="BuiltIn" }

    # [13] Wi-Fi Saved Passwords
    $wifiProfiles = (netsh wlan show profiles 2>$null) | Select-String "All User Profile"
    $msg13 = "พร้อมดึงรหัสผ่าน Wi-Fi (พบโปรไฟล์ที่บันทึกไว้ $($wifiProfiles.Count) รายการ)"
    $results += [PSCustomObject]@{ Id=13; Name="Wi-Fi Password Exporter"; Status="Green"; Detail=$msg13; Script="BUILTIN_13"; Type="BuiltIn" }

    # [14] Printer Queue & Spooler Hard Reset
    $spoolFiles = Get-ChildItem -Path "$env:SystemRoot\System32\spool\PRINTERS" -ErrorAction SilentlyContinue
    $st14  = if ($spoolFiles.Count -gt 0) { "Red" } else { "Green" }
    $msg14 = if ($spoolFiles.Count -gt 0) { "พบปัญหา! มีไฟล์งานพิมพ์ค้างในคิว $($spoolFiles.Count) รายการ" } else { "คิวงานพิมพ์ว่างปกติ ไม่มีงานค้าง" }
    $results += [PSCustomObject]@{ Id=14; Name="Printer Queue Hard Reset"; Status=$st14; Detail=$msg14; Script="BUILTIN_14"; Type="BuiltIn" }

    # [15] Remote Support & Reboot Timer
    $results += [PSCustomObject]@{ Id=15; Name="Remote & Reboot Timer"; Status="Green"; Detail="พร้อมเปิด Quick Assist / Remote Desktop / ตั้งเวลาปิดเครื่อง"; Script="BUILTIN_15"; Type="BuiltIn" }

    return $results
}

# ฟังก์ชันแสดงผลแยก 4 สีบนหน้าจอ (ฉบับแก้สีตรงเป๊ะ 100% ใน PowerShell ISE)
function Show-TriageBoard($items) {
    Clear-Host
    Write-Host "==========================================================================" -ForegroundColor Cyan
    Write-Host "      VOLKGAARD TECH : SMART DIAGNOSTIC & REPAIR TOOLKIT (15 TOOLS)       " -ForegroundColor Yellow
    Write-Host "==========================================================================" -ForegroundColor Cyan

    # 1. กลุ่มสีแดง (Critical Error)
    $redItems = $items | Where-Object { $_.Status -eq "Red" }
    if ($redItems) {
        Write-Host "`n [สีแดง - เสียหาย / ขัดข้อง (Critical Error - ควรแก้ไขทันที!)]" -ForegroundColor Red
        foreach ($m in $redItems) {
            Write-Host ("   [{0,2}] {1,-28} : {2}" -f $m.Id, $m.Name, $m.Detail) -ForegroundColor Red
        }
    }

    # 2. กลุ่มสีเหลือง (Warning)
    $yellowItems = $items | Where-Object { $_.Status -eq "Yellow" }
    if ($yellowItems) {
        Write-Host "`n [สีเหลือง - ควรบำรุงรักษา / เฝ้าระวัง (Warning - แนะนำให้ปรับปรุง)]" -ForegroundColor Yellow
        foreach ($m in $yellowItems) {
            Write-Host ("   [{0,2}] {1,-28} : {2}" -f $m.Id, $m.Name, $m.Detail) -ForegroundColor Yellow
        }
    }

    # 3. กลุ่มสีม่วง (Config / Mapping)
    $magentaItems = $items | Where-Object { $_.Status -eq "Magenta" }
    if ($magentaItems) {
        Write-Host "`n [สีม่วง - ตั้งค่าเพิ่มเติม / การเชื่อมต่อ (Config & Network Drive)]" -ForegroundColor Magenta
        foreach ($m in $magentaItems) {
            Write-Host ("   [{0,2}] {1,-28} : {2}" -f $m.Id, $m.Name, $m.Detail) -ForegroundColor Magenta
        }
    }

    # 4. กลุ่มสีเขียว (Healthy)
    $greenItems = $items | Where-Object { $_.Status -eq "Green" }
    if ($greenItems) {
        Write-Host "`n [สีเขียว - ปกติ / พร้อมใช้งาน (Healthy - ไม่จำเป็นต้องแก้ไข)]" -ForegroundColor Green
        foreach ($m in $greenItems) {
            Write-Host ("   [{0,2}] {1,-28} : {2}" -f $m.Id, $m.Name, $m.Detail) -ForegroundColor Green
        }
    }

    Write-Host "`n==========================================================================" -ForegroundColor Cyan
}

# ฟังก์ชันประมวลผลการรันแต่ละเครื่องมือ (ทั้งเรียกไฟล์ 01-09 และซ่อมในตัว 10-15)
function Invoke-ToolExecution($tool) {
    Write-Host "`n>>> กำลังเปิดใช้งาน: [$($tool.Id)] $($tool.Name) <<<" -ForegroundColor Yellow
    
    if ($tool.Type -eq "External") {
        $targetFile = Join-Path -Path $scriptDir -ChildPath $tool.Script
        if (Test-Path $targetFile) {
            & $targetFile
        } else {
            Write-Host "[Error] ไม่พบไฟล์ $($tool.Script) ในโฟลเดอร์ $scriptDir" -ForegroundColor Red
        }
        return
    }

    # เครื่องมือซ่อมด่วนในตัว (Built-in Tools 10 - 15)
    switch ($tool.Id) {
        10 {
            $ans = [System.Windows.Forms.MessageBox]::Show("ต้องการรันคำสั่งซ่อมไฟล์ระบบ Windows (DISM + SFC /scannow) หรือไม่?`n(อาจใช้เวลา 3-5 นาที)", "ยืนยันการซ่อมไฟล์ระบบ", "YesNo", "Warning")
            if ($ans -eq "Yes") {
                Write-Host "กำลังรัน DISM /Online /Cleanup-Image /RestoreHealth ..." -ForegroundColor Cyan
                DISM /Online /Cleanup-Image /RestoreHealth
                Write-Host "กำลังรัน sfc /scannow ..." -ForegroundColor Cyan
                sfc /scannow
                Write-Host "[สำเร็จ] ตรวจสอบและซ่อมแซมไฟล์ระบบเรียบร้อยแล้ว!" -ForegroundColor Green
            } else { Write-Host "[ยกเลิก] ผู้ใช้ยกเลิกคำสั่ง" -ForegroundColor Red }
        }
        11 {
            $ans = [System.Windows.Forms.MessageBox]::Show("ต้องการรีเซ็ตแคช Windows Update (รีสตาร์ต wuauserv และล้างไฟล์ค้าง) หรือไม่?", "ยืนยันการรีเซ็ต Windows Update", "YesNo", "Question")
            if ($ans -eq "Yes") {
                Stop-Service -Name wuauserv, bits -Force -ErrorAction SilentlyContinue
                Remove-Item -Path "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
                Set-Service -Name wuauserv -StartupType Automatic -ErrorAction SilentlyContinue
                Start-Service -Name wuauserv, bits -ErrorAction SilentlyContinue
                Write-Host "[สำเร็จ] รีเซ็ตระบบ Windows Update เรียบร้อยแล้ว!" -ForegroundColor Green
            } else { Write-Host "[ยกเลิก] ผู้ใช้ยกเลิกคำสั่ง" -ForegroundColor Red }
        }
        12 {
            Write-Host "--- จัดการเชื่อมต่อ Network Drive ---" -ForegroundColor Magenta
            Write-Host "  [1] เชื่อมต่อ Drive Z: เข้ากับโฟลเดอร์แชร์ (Map Network Drive)" -ForegroundColor White
            Write-Host "  [2] ยกเลิกการเชื่อมต่อ Drive Z: (Disconnect)" -ForegroundColor Yellow
            Write-Host "  [X] ยกเลิก (Cancel)" -ForegroundColor Red
            $sub = (Read-Host "เลือก [1], [2] หรือ [X]").ToUpper()
            if ($sub -eq "1") {
                $unc = Read-Host "พิมพ์ Path โฟลเดอร์แชร์ (เช่น \\$hostname\Share_IT)"
                if ($unc) {
                    net use Z: $unc /persistent:yes
                    Write-Host "[สำเร็จ] เชื่อมต่อ Drive Z: -> $unc เรียบร้อย!" -ForegroundColor Green
                }
            } elseif ($sub -eq "2") {
                net use Z: /delete /y 2>$null
                Write-Host "[สำเร็จ] ยกเลิก Drive Z: เรียบร้อย!" -ForegroundColor Yellow
            }
        }
        13 {
            Write-Host "กำลังดึงรายชื่อ Wi-Fi และรหัสผ่านที่บันทึกไว้ในเครื่อง..." -ForegroundColor Cyan
            $profiles = (netsh wlan show profiles) | Select-String "All User Profile" | ForEach-Object { ($_ -split ":")[1].Trim() }
            $wifiList = @()
            foreach ($p in $profiles) {
                $passLine = (netsh wlan show profile name="$p" key=clear) | Select-String "Key Content"
                $pass = if ($passLine) { ($passLine -split ":")[1].Trim() } else { "(ไม่มีรหัสผ่าน / Enterprise)" }
                Write-Host ("  • Wi-Fi: {0,-25} | รหัสผ่าน: {1}" -f $p, $pass) -ForegroundColor Green
                $wifiList += [PSCustomObject]@{ WiFi_SSID = $p; Password = $pass; ExportedDate = (Get-Date -Format "yyyy-MM-dd HH:mm") }
            }
            if ($wifiList.Count -gt 0) {
                $csvPath = "$scriptDir\WiFi_Passwords_Backup_$(Get-Date -Format 'yyyy-MM-dd').csv"
                $wifiList | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8
                Write-Host "`n[บันทึกสำเร็จ] ส่งออกรหัส Wi-Fi ลงไฟล์ CSV ที่: $csvPath" -ForegroundColor Cyan
            }
        }
        14 {
            $ans = [System.Windows.Forms.MessageBox]::Show("ต้องการล้างคิวงานพิมพ์ที่ค้างทั้งหมดและรีสตาร์ต Print Spooler หรือไม่?", "ยืนยันการล้างคิวปริ้นเตอร์", "YesNo", "Warning")
            if ($ans -eq "Yes") {
                Stop-Service -Name Spooler -Force -ErrorAction SilentlyContinue
                Remove-Item -Path "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
                Start-Service -Name Spooler -ErrorAction SilentlyContinue
                Write-Host "[สำเร็จ] ล้างคิวงานพิมพ์ค้างและเปิดบริการปริ้นเตอร์ใหม่เรียบร้อย!" -ForegroundColor Green
            } else { Write-Host "[ยกเลิก] ผู้ใช้ยกเลิกคำสั่ง" -ForegroundColor Red }
        }
        15 {
            Write-Host "--- เครื่องมือรีโมตและตั้งเวลาปิด/รีสตาร์ตเครื่อง ---" -ForegroundColor Cyan
            Write-Host "  [1] เปิด Remote Desktop (mstsc)" -ForegroundColor White
            Write-Host "  [2] เปิด Quick Assist (รีโมตช่วยเหลือด่วน)" -ForegroundColor White
            Write-Host "  [3] ตั้งเวลา Restart เครื่องในอีก 60 วินาที" -ForegroundColor Yellow
            Write-Host "  [4] ยกเลิกการตั้งเวลาปิด/รีสตาร์ตเครื่อง (shutdown -a)" -ForegroundColor Green
            $sub = (Read-Host "เลือก [1-4] หรือ [X] เพื่อยกเลิก").ToUpper()
            switch ($sub) {
                "1" { Start-Process "mstsc.exe" }
                "2" { Start-Process "quickassist.exe" -ErrorAction SilentlyContinue }
                "3" { shutdown /r /t 60; Write-Host "ระบบจะ Restart ใน 60 วินาที!" -ForegroundColor Yellow }
                "4" { shutdown /a; Write-Host "ยกเลิกการตั้งเวลาเรียบร้อย!" -ForegroundColor Green }
            }
        }
    }
}

# ================= เริ่มต้นการทำงานหลัก =================
$triageResults = Invoke-SmartSystemTriage
Show-TriageBoard -items $triageResults

# ตรวจสอบรายการที่เสียหาย (Red) หรือควรแก้ไข (Yellow) เพื่อถามไล่แก้ทีละจุด
$issuesToFix = $triageResults | Where-Object { $_.Status -in @("Red", "Yellow") }

if ($issuesToFix.Count -gt 0) {
    $issueSummary = ($issuesToFix | ForEach-Object { "  • [$($_.Id)] $($_.Name): $($_.Detail)" }) -join "`n"
    $pop = [System.Windows.Forms.MessageBox]::Show(
        "ตรวจพบจุดที่ควรแก้ไข/บำรุงรักษา $($issuesToFix.Count) รายการ:`n`n$issueSummary`n`nต้องการเริ่มไล่แก้ไขทีละรายการอัตโนมัติเลยหรือไม่?`n(กด Yes เพื่อเริ่มแก้ทีละจุด / กด No เพื่อเข้าหน้าเมนูเลือกเอง)",
        "IT SUPPORT - ตรวจพบรายการที่ควรแก้ไข",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )

    if ($pop -eq [System.Windows.Forms.DialogResult]::Yes) {
        for ($i = 0; $i -lt $issuesToFix.Count; $i++) {
            $currentIssue = $issuesToFix[$i]
            Invoke-ToolExecution -tool $currentIssue
            
            if ($i -lt ($issuesToFix.Count - 1)) {
                $nextIssue = $issuesToFix[$i + 1]
                Write-Host "`n--------------------------------------------------------------------------" -ForegroundColor DarkGray
                $nextAns = (Read-Host "แก้ไขข้อ [$($currentIssue.Id)] เสร็จแล้ว -> ต้องการแก้ข้อถัดไป [$($nextIssue.Id) $($nextIssue.Name)] ต่อเลยไหม? (Y = แก้ต่อ / M = ไปเมนูหลัก / X = ออก)").ToUpper()
                if ($nextAns -eq "X") { exit }
                if ($nextAns -ne "Y") { break }
            }
        }
        Write-Host "`n[เสร็จสิ้นการไล่แก้ไขปัญหาตามรายการ] กำลังอัปเดตสถานะหน้าจอ..." -ForegroundColor Green
        Start-Sleep -Seconds 1
        $triageResults = Invoke-SmartSystemTriage
    }
}

# ลูปเมนูหลักสำหรับเลือกใช้งานทั้ง 15 เครื่องมือได้ตลอดเวลา
while ($true) {
    Show-TriageBoard -items $triageResults
    Write-Host "คำสั่งควบคุม:" -ForegroundColor White
    Write-Host "  • พิมพ์หมายเลข [1 - 15] เพื่อเรียกใช้งานหรือซ่อมแซมหัวข้อนั้นๆ" -ForegroundColor Cyan
    Write-Host "  • พิมพ์ [R] เพื่อสแกนตรวจสุขภาพระบบใหม่อีกรอบ (Re-Scan)" -ForegroundColor Green
    Write-Host "  • พิมพ์ [X] เพื่อออกจากโปรแกรม (Exit)" -ForegroundColor Red

    $cmd = (Read-Host "`nเลือกคำสั่ง [1-15], [R] หรือ [X]").ToUpper()

    if ($cmd -eq "X" -or $cmd -eq "") {
        Write-Host "`n[ปิดโปรแกรม] ขอบคุณที่ใช้งาน Volkgaard Tech IT Support Toolkit ครับ!" -ForegroundColor Red
        break
    } elseif ($cmd -eq "R") {
        $triageResults = Invoke-SmartSystemTriage
    } elseif ($cmd -match "^\d+$" -and [int]$cmd -ge 1 -and [int]$cmd -le 15) {
        $selectedTool = $triageResults | Where-Object { $_.Id -eq [int]$cmd }
        Invoke-ToolExecution -tool $selectedTool
        Read-Host "`nกด Enter เพื่ออัปเดตสถานะและกลับสู่หน้าเมนูหลัก..."
        $triageResults = Invoke-SmartSystemTriage
    } else {
        Write-Host "[Error] กรุณาพิมพ์ตัวเลข 1-15, R หรือ X เท่านั้นครับ" -ForegroundColor Red
        Start-Sleep -Seconds 1
    }
}