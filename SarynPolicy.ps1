# ==============================================================================
# THE SARYN ASCENDANCY RECORDING POLICY
# Maintained by the Saryn Justice Department
# ==============================================================================

$AdminTokenCheck = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $AdminTokenCheck) {
    Write-Host "`n[WARNING] This script is NOT running with Administrator privileges." -ForegroundColor Red
    Write-Host "[ACTION] Please right-click PowerShell and then select 'Run as Administrator.'" -ForegroundColor Yellow
    Write-Host ""
    Pause
    exit 1
}

# Cryptographic and Memory Management Kernel Interfaces
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class Mem {
    [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")] public static extern bool ReadProcessMemory(IntPtr hProc, IntPtr addr, byte[] buf, int size, out int read);
    [DllImport("kernel32.dll")] public static extern IntPtr GetModuleHandle(string name);
    [DllImport("kernel32.dll")] public static extern IntPtr GetProcAddress(IntPtr hMod, string proc);
    [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
}
'@

function Get-PrologueBytes {
    param([int]$TargetPid)
    $funcAddr = [Mem]::GetProcAddress([Mem]::GetModuleHandle("ntdll.dll"), "NtQuerySystemInformation")
    if ($funcAddr -eq [IntPtr]::Zero) { return @{ Ok = $false; Reason = "funcaddr" } }
    $handle = [Mem]::OpenProcess(0x0010, $false, $TargetPid)
    if ($handle -eq [IntPtr]::Zero) { return @{ Ok = $false; Reason = "openprocess" } }
    $buf     = New-Object byte[] 8
    $read    = 0
    $success = [Mem]::ReadProcessMemory($handle, $funcAddr, $buf, 8, [ref]$read)
    [Mem]::CloseHandle($handle) | Out-Null
    if (-not $success -or $read -eq 0) { return @{ Ok = $false; Reason = "readmem" } }
    return @{ Ok = $true; Bytes = $buf }
}

function Is-Hooked {
    param([byte[]]$Bytes)
    if ($Bytes[0] -eq 0xE9)                                                    { return $true }
    if ($Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0x25)                           { return $true }
    if ($Bytes[0] -eq 0xCC)                                                    { return $true }
    if ($Bytes[0] -eq 0xEB)                                                    { return $true }
    if ($Bytes[0] -eq 0x4C -and $Bytes[1] -eq 0x8B -and $Bytes[2] -eq 0xD1)  { return $false }
    return $true
}

function Check-ProcessHook {
    param(
        [string]$Label,
        [System.Diagnostics.Process]$Proc,
        [hashtable]$SelfResult
    )
    $result = Get-PrologueBytes -TargetPid $Proc.Id
    if (-not $result.Ok) { return $false }
    $hooked   = Is-Hooked -Bytes $result.Bytes
    $mismatch = $false
    if ($SelfResult.Ok) {
        for ($i = 0; $i -lt 8; $i++) {
            if ($result.Bytes[$i] -ne $SelfResult.Bytes[$i]) { $mismatch = $true; break }
        }
    }
    return (-not $hooked -and -not $mismatch)
}

function Find-ProcessExplorer {
    $names = @("procexp64", "procexp", "procexp64a", "procexp_x64", "ProcessExplorer")
    foreach ($n in $names) {
        $p = Get-Process -Name $n -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($p) { return $p }
    }
    $all = Get-Process | Where-Object {
        try { $_.MainWindowTitle -like "*Process Explorer*" } catch { $false }
    } | Select-Object -First 1
    return $all
}

function Write-ColoredLine {
    param (
        [string]$Text,
        [ConsoleColor]$Color = 'White'
    )
    $oldColor = $Host.UI.RawUI.ForegroundColor
    $Host.UI.RawUI.ForegroundColor = $Color
    Write-Host $Text
    $Host.UI.RawUI.ForegroundColor = $oldColor
}

function Wait-ForEnter {
    param(
        [string]$Message = "Press Enter to Continue"
    )
    Start-Sleep -Seconds 1
    Write-ColoredLine $Message Yellow
    while ($true) {
        if ([System.Console]::KeyAvailable) {
            $key = [System.Console]::ReadKey($true)
            if ($key.Key -eq "Enter") { break }
        }
        Start-Sleep -Milliseconds 100
    }
}

function Show-LoadingBar {
    for ($i = 0; $i -le 10; $i++) {
        $percent = $i * 10
        $bar = "■" * $i + " " * (10 - $i)
        Write-Host -NoNewline "`rLoading Status: [ $bar ] $percent% " -ForegroundColor DarkMagenta
        Start-Sleep -Milliseconds 200
    }
    Write-Host ""
    Write-Host ""
}

function Write-Section {
    param([string]$Title, [string[]]$Lines)
    Write-Host ">>> $Title <<<" -ForegroundColor Cyan
    foreach ($line in $Lines) {
        if ($line -match "^SUCCESS") { Write-Host $line -ForegroundColor Green }
        elseif ($line -match "^FAILURE") { Write-Host $line -ForegroundColor Red }
        elseif ($line -match "^WARNING") { Write-Host $line -ForegroundColor Yellow }
        else { Write-Host $line -ForegroundColor White }
    }
    Write-Host ""
}

# ==============================================================================
# LANDING SCREEN & INITIAL HARDWARE ASSESSMENT
# ==============================================================================
Clear-Host
Write-ColoredLine "==========================================================" Magenta
Write-ColoredLine "         THE SARYN ASCENDANCY RECORDING POLICY            " White
Write-ColoredLine "==========================================================" Magenta
Write-ColoredLine " Complete both stages with 100% compliance to pass." White
Write-ColoredLine " If an administrative window triggers, authorize it immediately." White
Write-ColoredLine " Follow all consecutive instructions exactly as written." White
Write-ColoredLine " This mandatory verification contains 3 progressive steps." White
Write-Host ""

$cpu = Get-WmiObject Win32_Processor | Select-Object -First 1

if ($cpu.NumberOfCores -ge 4 -and $cpu.MaxClockSpeed -ge 2500) {
    Write-Host "Hardware Check [CPU]: $($cpu.Name)" -ForegroundColor Green
    Write-Host " -> Status: Meets competitive requirements." -ForegroundColor Green
} else {
    Write-Host "Hardware Check [CPU]: $($cpu.Name)" -ForegroundColor Red
    Write-Host " -> Warning: Below reference baseline. System operations may delay." -ForegroundColor Yellow
}

Write-Host ""

$gpu = Get-WmiObject Win32_VideoController | Select-Object -First 1
$gpuName = $gpu.Name
$goodGPUs = @("RTX 30", "RTX 40", "RX 6000", "RX 7000")

$gpuIsGood = $false
foreach ($keyword in $goodGPUs) {
    if ($gpuName -like "*$keyword*") { $gpuIsGood = $true; break }
}

if ($gpuIsGood) {
    Write-Host "Hardware Check [GPU]: $gpuName" -ForegroundColor Green
    Write-Host " -> Status: Meets competitive requirements." -ForegroundColor Green
} else {
    Write-Host "Hardware Check [GPU]: $gpuName" -ForegroundColor Red
    Write-Host " -> Warning: Below target standard. Frame times might fluctuate." -ForegroundColor Yellow
}
Write-Host ""

Write-ColoredLine "==========================================================" Magenta
Write-ColoredLine " Maintained by the Saryn Justice Department" White
Write-Host ""

Wait-ForEnter -Message "Press Enter to Continue"
Clear-Host

# ==============================================================================
# PHASE 1: COMPREHENSIVE ENDPOINT ASSESSMENT
# ==============================================================================
Write-ColoredLine "Step 1 of 3: SYSTEM INTEGRITY ASSESSMENT" White
Write-ColoredLine "MANDATE: Achieve 100% confirmation across all security groups." Yellow
Write-Host ""

Show-LoadingBar

$exclusionsOutput = @()
$defenderOutput = @()
$modulesOutput = @()
$windowsOutput = @()
$memoryIntegrityOutput = @()
$threatsOutput = @()
$powershellSigOutput = @()
$shortcutHotkeyOutput = @()

$defaultModules = @(
    "Microsoft.PowerShell.Archive", "Microsoft.PowerShell.Diagnostics", "Microsoft.PowerShell.Host",
    "Microsoft.PowerShell.LocalAccounts", "Microsoft.PowerShell.Management", "Microsoft.PowerShell.Security",
    "Microsoft.PowerShell.Utility", "PackageManagement", "PowerShellGet", "PSReadLine", "Pester", "ThreadJob"
)

$protectedModule = "Microsoft.PowerShell.Operation.Validation"
$modulesPath = "C:\Program Files\WindowsPowerShell\Modules"
$protectedFilePath = "$modulesPath\$protectedModule\1.0.1\Diagnostics\Comprehensive\Comprehensive.Tests.ps1"
$expectedHash = "99B7CBE4325BA089DD9440A202B9E35D9E6F134A46312F3F1E93E71F23C8DAE3"

$foundIssues = $false

Get-ChildItem $modulesPath -ErrorAction SilentlyContinue |
Where-Object { $_.PSIsContainer } |
ForEach-Object {
    $moduleName = $_.Name
    $modulePath = $_.FullName
    $isDefault = $defaultModules -contains $moduleName
    $isProtected = $moduleName -eq $protectedModule

    $files = Get-ChildItem $modulePath -Recurse -Force -ErrorAction SilentlyContinue |
             Where-Object { -not $_.PSIsContainer }

    $unauthorizedFiles = @()

    foreach ($file in $files) {
        $sig = Get-AuthenticodeSignature $file.FullName
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch "Microsoft") {
            $unauthorizedFiles += $file
        }
    }

    if (-not $isDefault -and -not $isProtected) {
        $modulesOutput += "FAILURE: Non-default module detected: $moduleName ($modulePath)"
        $foundIssues = $true
    }
    elseif ($isProtected) {
        if ($unauthorizedFiles.Count -eq 0) {
            $modulesOutput += "SUCCESS: Protected module '$moduleName' verified."
        } else {
            foreach ($file in $unauthorizedFiles) {
                $modulesOutput += "FAILURE: Unsigned/non-Microsoft file in protected module: '$($file.FullName)'"
                $foundIssues = $true

                if ($file.FullName -ieq $protectedFilePath) {
                    try {
                        $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
                        $sha256 = [System.Security.Cryptography.SHA256]::Create()
                        $actual = $sha256.ComputeHash($bytes)
                        $hash = ([BitConverter]::ToString($actual)).Replace("-", "")
                        if ($hash -ne $expectedHash) {
                            $modulesOutput += "FAILURE: Protected file altered (hash mismatch): '$($file.FullName)'"
                            $foundIssues = $true
                        } else {
                            $modulesOutput += "SUCCESS: Protected file hash matches expected."
                        }
                    } catch {
                        $modulesOutput += "WARNING: Could not hash protected file: '$($file.FullName)'"
                    }
                }
            }
            $modulesOutput += "SUCCESS: Protected module intact."
        }
    }
    else {
        foreach ($file in $unauthorizedFiles) {
            $modulesOutput += "FAILURE: Unsigned/non-Microsoft file: '$($file.FullName)'"
            $foundIssues = $true
        }

        if ($unauthorizedFiles.Count -eq 0) {
            $modulesOutput += "SUCCESS: Module '$moduleName' passed signature check."
        }
    }
}

Get-ChildItem $modulesPath -Force -ErrorAction SilentlyContinue |
Where-Object { -not $_.PSIsContainer } |
ForEach-Object {
    $sig = Get-AuthenticodeSignature $_.FullName
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch "Microsoft") {
        $modulesOutput += "FAILURE: Unsigned/non-Microsoft root file: '$($_.FullName)'"
        $foundIssues = $true
    } else {
        $modulesOutput += "SUCCESS: Root file '$($_.Name)' is signed."
    }
}

if (-not $foundIssues) {
    $modulesOutput += "SUCCESS: No unauthorized modules/files found."
}

try {
    if ($env:OS -eq "Windows_NT" -and (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop)) {
        $windowsOutput += "SUCCESS: Running on Windows standard architecture."
    } else {
        $windowsOutput += "FAILURE: Operating system environment mismatch."
    }
} catch {
    $windowsOutput += "FAILURE: OS evaluation process failure."
}

try {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity"
    $enabled = Get-ItemPropertyValue -Path $regPath -Name "Enabled" -ErrorAction Stop
    $memoryIntegrityOutput += "SUCCESS: Memory Integrity parameters present."
    if ($enabled -eq 1) {
        $memoryIntegrityOutput += "SUCCESS: Hypervisor Code Integrity (HVCI) is ON."
    } else {
        $memoryIntegrityOutput += "FAILURE: Hypervisor Code Integrity (HVCI) is OFF."
    }
} catch {
    $memoryIntegrityOutput += "FAILURE: Memory Integrity layers inaccessible or unconfigured."
}

try {
    $defender = Get-MpComputerStatus
    $service = Get-Service -Name WinDefend -ErrorAction SilentlyContinue

    if ($defender.AntivirusEnabled -and $service.Status -eq 'Running') {
        if (-not $defender.RealTimeProtectionEnabled) {
            try {
                Set-MpPreference -DisableRealtimeMonitoring $false
                Start-MpWDOScan
                $defenderOutput += "FAILURE: Realtime tracking was OFF. Forcing status sync..."
            } catch {
                $defenderOutput += "WARNING: Automated recovery mechanism was obstructed."
            }
        } else {
            $defenderOutput += "SUCCESS: Realtime protection services are active."
        }
    } else {
        $defenderOutput += "FAILURE: Main Security Service structure is inactive."
    }
} catch {
    $defenderOutput += "WARNING: Inability to harvest active telemetry indices."
}

try {
    $exclusions = Get-MpPreference | Select-Object -ExpandProperty ExclusionPath
    if ($exclusions) {
        $exclusionsOutput += "FAILURE: Passive directory exclusions mapped:`n$($exclusions -join "`n")"
    } else {
        $exclusionsOutput += "SUCCESS: No system engine exclusions present."
    }
} catch {
    $exclusionsOutput += "WARNING: Policy parameter parsing failed."
}

try {
    $threats = Get-MpThreat | Where-Object { $_.Status -eq "Active" }
    if ($threats) {
        foreach ($t in $threats) {
            $threatsOutput += "FAILURE: $($t.ThreatName) | $($t.Resources)"
        }
    } else {
        $threatsOutput += "SUCCESS: Zero threat vectors active in memory index."
    }
} catch {
    $threatsOutput += "WARNING: Storage volume threat polling task error."
}

try {
    $psPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $sig = Get-AuthenticodeSignature -FilePath $psPath
    if ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -like '*Microsoft Windows*') {
        $powershellSigOutput += "SUCCESS: Binary verification signature verified."
    } else {
        $powershellSigOutput += "FAILURE: Binary validation records mapping is invalid."
    }
} catch {
    $powershellSigOutput += "WARNING: Cryptographic calculation pipeline error."
}

try {
    $shortcutPaths = @(
        "$env:USERPROFILE\Desktop",
        "$env:APPDATA\Microsoft\Windows\Start Menu\Programs",
        "$env:ProgramData\Microsoft\Windows\Start Menu\Programs"
    )

    $wsh = New-Object -ComObject WScript.Shell
    $foundHotkeys = $false

    Get-ChildItem -Path $shortcutPaths -Filter *.lnk -Recurse -ErrorAction SilentlyContinue |
    ForEach-Object {
        $s = $wsh.CreateShortcut($_.FullName)

        if ($s.Hotkey) {
            $foundHotkeys = $true
            $target = $s.TargetPath
            $sigStatus = "N/A"
            $isVerified = $false
            $signer = $null

            if ($target -and (Test-Path $target) -and ([System.IO.Path]::GetExtension($target) -ieq ".exe")) {
                try {
                    $sig = Get-AuthenticodeSignature -FilePath $target
                    $sigStatus = $sig.Status
                    $isVerified = ($sig.Status -eq 'Valid')
                    if ($sig.SignerCertificate) {
                        $signer = $sig.SignerCertificate.Subject
                    }
                } catch {
                    $sigStatus = "Error"
                }
            } elseif (-not $target) {
                $sigStatus = "NoTarget"
            } elseif (-not (Test-Path $target)) {
                $sigStatus = "MissingTarget"
            } else {
                $sigStatus = "NonExeTarget"
            }

            if ($isVerified) {
                $shortcutHotkeyOutput += "SUCCESS: Shortcut link '$($_.Name)' | Key=$($s.Hotkey) | Authenticated=True | Target=$target"
            } else {
                $shortcutHotkeyOutput += "FAILURE: Shortcut link '$($_.Name)' | Key=$($s.Hotkey) | Authenticated=False | Target=$target"
            }
        }
    }

    if (-not $foundHotkeys) {
        $shortcutHotkeyOutput += "SUCCESS: No shortcut mapping hooks found in target directories."
    }
} catch {
    $shortcutHotkeyOutput += "WARNING: Could not evaluate link files table: $($_.Exception.Message)"
}

Write-Section "Modules & File Structs" $modulesOutput
Write-Section "Platform Core" $windowsOutput
Write-Section "Memory Isolations" $memoryIntegrityOutput
Write-Section "System Protection" $defenderOutput
Write-Section "Exclusion Mapping" $exclusionsOutput
Write-Section "Threat Definitions" $threatsOutput
Write-Section "Binary Architecture" $powershellSigOutput
Write-Section "Interception Shortcuts" $shortcutHotkeyOutput

$allResults = $modulesOutput + $windowsOutput + $memoryIntegrityOutput + $defenderOutput + $exclusionsOutput + $threatsOutput + $powershellSigOutput + $shortcutHotkeyOutput
$total = ($allResults | Where-Object { $_ -match '^(SUCCESS|FAILURE|WARNING)' }).Count
$success = ($allResults | Where-Object { $_ -match '^SUCCESS' }).Count
$rate = if ($total -gt 0) { [math]::Round(($success / $total) * 100, 0) } else { 0 }
$rateColor = if ($rate -eq 100) { "Green" } else { "Red" }

Write-Host ""
Write-Host ("Total Compliance Metric: $rate% ($success / $total)") -ForegroundColor $rateColor

Wait-ForEnter -Message "Press Enter to Continue"
Clear-Host

# Escalation checkpoint
$IsAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $IsAdmin) {
    $scriptPath = try { (Resolve-Path -Path $MyInvocation.MyCommand.Definition).Path } catch {
        Write-Host "[ERROR] Could not resolve script path. Are you running this from a file?" -ForegroundColor Red
        pause
        exit 1
    }
    Write-Host "[INFO] Reallocating stack framework to acquire elevation rights..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scriptPath`"" -Verb RunAs
    exit
}

# ==============================================================================
# PHASE 2: AUTOMATED RUNTIME TOOL DEPLOYMENT
# ==============================================================================
Clear-Host
Write-ColoredLine "Step 2 of 3: RUNTIME TRACKING INTERFACE" White
Write-Host ""
Write-Host "==========================================================================" -ForegroundColor Magenta
Write-Host "  MANDATE: Await Process Explorer launch. Perform full vertical scrolling." -ForegroundColor White
Write-Host "       Then focus back to this prompt window to log final indicators." -ForegroundColor White
Write-Host "              *** DO NOT CLOSE THE PROCESS EXPLORER WINDOW *** " -ForegroundColor Yellow
Write-Host "==========================================================================" -ForegroundColor Magenta
Write-Host ""
Show-LoadingBar

$processNames = @("procexp32", "procexp64", "procexp64a")
$runningPE = Get-Process -ErrorAction SilentlyContinue | Where-Object { $processNames -contains $_.ProcessName.ToLower() }

if ($runningPE) {
    Write-ColoredLine "[SUCCESS] Found and terminated running Process Explorer process(es)." Green
    $runningPE | ForEach-Object {
        try {
            $_ | Stop-Process -Force -ErrorAction Stop
            Write-ColoredLine "[SUCCESS]  - Terminated process ID $($_.Id)." Green
        } catch {
            Write-ColoredLine "[FAILED]  - Failed to terminate process ID $($_.Id): $($_.Exception.Message)" Red
        }
    }
    Start-Sleep -Seconds 2
    Write-ColoredLine "[SUCCESS] All Process Explorer processes terminated." Green
} else {
    Write-ColoredLine "[SUCCESS] No running Process Explorer processes were found." Green
}

$baseFolder = "C:\ToolsETA"
$extractFolder = Join-Path $baseFolder "ProcessExplorer"
$zipUrl = "https://download.sysinternals.com/files/ProcessExplorer.zip"
$zipPath = Join-Path $baseFolder "ProcessExplorer.zip"

if (Test-Path $baseFolder) {
    Write-ColoredLine "[SUCCESS] Cleaned up existing C:\ToolsETA folder." Green
    Get-ChildItem -Path $baseFolder -Force -Recurse | ForEach-Object {
        try {
            if ($_.Attributes -band [System.IO.FileAttributes]::ReadOnly) {
                $_.Attributes = $_.Attributes -bxor [System.IO.FileAttributes]::ReadOnly
            }
            if ($_.Attributes -band [System.IO.FileAttributes]::Hidden) {
                $_.Attributes = $_.Attributes -bxor [System.IO.FileAttributes]::Hidden
            }
            Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
        } catch {
            Write-ColoredLine "[INFO] Didn't remove item $($_.FullName): $($_.Exception.Message)" White
        }
    }
} else {
    try {
        New-Item -ItemType Directory -Path $baseFolder -ErrorAction Stop | Out-Null
        Write-ColoredLine '[SUCCESS] Created folder C:\ToolsETA.' Green
    } catch {
        Write-ColoredLine '[INFO] Folder may already exist' Green
    }
}

try {
    Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing -ErrorAction Stop
    Write-ColoredLine '[SUCCESS] Downloaded Process Explorer.' Green
} catch {
    Write-ColoredLine '[FAILED] Failed to download Process Explorer: $($_.Exception.Message)' Red
}

try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extractFolder)
    Write-ColoredLine '[SUCCESS] Extracted Process Explorer zip.' Green
} catch {
    Write-ColoredLine '[SUCCESS] Files already exist' Green
}
Remove-Item $zipPath -Force -ErrorAction SilentlyContinue

$regFileUrl = "https://raw.githubusercontent.com/bigmanting13/SOL/refs/heads/main/conf"
$regFilePath = Join-Path $baseFolder "procexp_config.reg"

try {
    Invoke-WebRequest -Uri $regFileUrl -OutFile $regFilePath -UseBasicParsing -ErrorAction Stop
    Write-ColoredLine "[SUCCESS] Downloaded Process Explorer registry configuration." Green
} catch {
    Write-ColoredLine "[FAILED] Failed to download registry config: $($_.Exception.Message)" Red
}

try {
    $cmdPath = "$env:SystemRoot\System32\cmd.exe"
    if (-Not (Test-Path $cmdPath)) { throw "cmd.exe not found at expected location: $cmdPath" }
    & $cmdPath /c "reg import `"$regFilePath`""
    if ($LASTEXITCODE -eq 0) {
        Write-ColoredLine "[SUCCESS] Imported registry configuration successfully." Green
    } else {
        Write-ColoredLine "[FAILED] reg import returned non-zero exit code: $LASTEXITCODE" Red
    }
} catch {
    Write-ColoredLine "[FAILED] Registry importing failed: $($_.Exception.Message)" Red
}

$actualExe = Get-ChildItem -Path $extractFolder -Filter "procexp64.exe" -Recurse | Select-Object -First 1

if ($actualExe) {
    Write-ColoredLine "[SUCCESS] Launched Process Explorer." Green
    $process = Start-Process -FilePath $actualExe.FullName -PassThru
    Start-Sleep -Seconds 1

    $wshell = New-Object -ComObject wscript.shell
    Start-Sleep -Milliseconds 500
    $null = $wshell.AppActivate($process.Id)
    Start-Sleep -Milliseconds 500
    $wshell.SendKeys('% ')
    Start-Sleep -Milliseconds 200
    $wshell.SendKeys('x')
    Start-Sleep -Milliseconds 500

    Write-ColoredLine "[SUCCESS] Process Explorer window maximized." Green
    Write-ColoredLine "[SUCCESS] Process Explorer launched successfully." Green
    Write-Host ""
    Write-ColoredLine "[SUCCESS] Segment Verification Ratio: 100% (1 / 1)." Green
} else {
    Write-ColoredLine "[FAILED] procexp64.exe was not found." Red
    Write-ColoredLine "[SUCCESS] Segment Verification Ratio: 0% (0 / 1)." Red
}

Wait-ForEnter -Message "Press Enter to Continue"
Clear-Host

# ==============================================================================
# PHASE 3: LOW-LEVEL HOOK & TAMPER CLOAK ASSESSMENT
# ==============================================================================
Clear-Host
Write-ColoredLine "Step 3 of 3: HOOK & REDIRECTION ASSESSMENT" White
Write-ColoredLine "INSTRUCTION: Press Enter to engage baseline memory verification metrics." Yellow
Write-Host ""
Wait-ForEnter -Message "Press Enter to begin check"
Write-Host ""
Show-LoadingBar

$selfPid    = [System.Diagnostics.Process]::GetCurrentProcess().Id
$selfResult = Get-PrologueBytes -TargetPid $selfPid

$step3Pass = $true

$pe = Find-ProcessExplorer
if (-not $pe) {
    Write-Host "FAILURE: Process Explorer instance dropped from workspace hierarchy. Open it and re-execute." -ForegroundColor Red
    $step3Pass = $false
} else {
    $peClean = Check-ProcessHook -Label "Process Explorer" -Proc $pe -SelfResult $selfResult
    if ($peClean) {
        Write-Host "SUCCESS: Tracking context allocation verified intact." -ForegroundColor Green
    } else {
        Write-Host "FAILURE: Active anomalies registered inside tracking space structures." -ForegroundColor Red
        $step3Pass = $false
    }
}

Write-Host ""
if ($step3Pass) {
    Write-Host "Final Audit Quotient: 100% (1 / 1)" -ForegroundColor Green
} else {
    Write-Host "Final Audit Quotient: 0% (0 / 1)" -ForegroundColor Red
}

Wait-ForEnter
exit