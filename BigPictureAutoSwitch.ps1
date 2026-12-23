# BigPictureAutoSwitch - opens Steam Big Picture when a controller turns on
# and leaves it (or closes Steam) when the controller turns off.
param(
    [switch]$Install,
    [switch]$Uninstall,
    [switch]$Test
)

# ============ SETTINGS (run Install.bat again after changing them) ============
$SwitchToTV      = $false          # $true = show the picture only on the second screen (TV) - experimental
$OnPowerOff      = 'DesktopMode'   # 'DesktopMode' = leave Big Picture | 'CloseSteam' = exit Steam | 'Nothing'
$OffDelaySeconds = 10              # seconds without a controller before it counts as off (ignores short drops)
# ==============================================================================

$InstallDir = Join-Path "$env:LOCALAPPDATA" 'BigPictureAutoSwitch'
$Shortcut   = Join-Path "$env:APPDATA" 'Microsoft\Windows\Start Menu\Programs\Startup\BigPictureAutoSwitch.lnk'
$LogFile    = Join-Path $InstallDir 'log.txt'

function Write-Log([string]$Message) {
    $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Write-Host $line
    try {
        if (Test-Path $InstallDir) {
            if ((Test-Path $LogFile) -and (Get-Item $LogFile).Length -gt 200KB) { Remove-Item $LogFile }
            Add-Content -Path $LogFile -Value $line
        }
    } catch {}
}

function Stop-OtherInstances {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*BigPictureAutoSwitch.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

if ($Install) {
    $ErrorActionPreference = 'Stop'
    Stop-OtherInstances
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    $target = Join-Path $InstallDir 'BigPictureAutoSwitch.ps1'
    Copy-Item -Path $PSCommandPath -Destination $target -Force

    # conhost --headless runs PowerShell without any window
    $arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$target`""
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($Shortcut)
    $link.TargetPath = "$env:SystemRoot\System32\conhost.exe"
    $link.Arguments  = $arguments
    $link.Save()

    Start-Process -FilePath $Shortcut
    Write-Host ''
    Write-Host 'Installed! It is running now and will start with Windows.' -ForegroundColor Green
    Write-Host 'Turn the controller off, wait about 15 seconds and turn it on again to try it.'
    return
}

if ($Uninstall) {
    Stop-OtherInstances
    Remove-Item $Shortcut -Force -ErrorAction SilentlyContinue
    Remove-Item $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host 'Uninstalled.' -ForegroundColor Green
    return
}

# Controllers are read through XInput (the same API games use)
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class XInputNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct State {
        public uint Packet; public ushort Buttons; public byte LT; public byte RT;
        public short LX; public short LY; public short RX; public short RY;
    }
    [DllImport("xinput1_4.dll")]
    public static extern uint XInputGetState(uint index, out State state);
}
'@

# Returns the XInput slots (1-4) that have a controller
function Get-Controllers {
    $connected = @()
    foreach ($i in 0..3) {
        $state = New-Object XInputNative+State
        if ([XInputNative]::XInputGetState($i, [ref]$state) -eq 0) { $connected += ($i + 1) }
    }
    return ,$connected
}

if ($Test) {
    Write-Host 'TEST MODE - turn your controllers on and off and watch. Close the window to exit.' -ForegroundColor Cyan
    $previous = $null
    while ($true) {
        $pads = Get-Controllers
        $text = if ($pads.Count) { "Controller(s) ON in XInput slot(s): $($pads -join ', ')" } else { 'No controller detected by XInput' }
        if ($text -ne $previous) {
            Write-Host ''
            Write-Log $text
            Start-Sleep -Seconds 2
            # 8BitDo USB devices (vendor ID 2DC8), useful for troubleshooting
            Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
                Where-Object { $_.InstanceId -match 'VID_2DC8' } |
                ForEach-Object { if ($_.InstanceId -match 'PID_([0-9A-F]{4})') { "{0}  (PID {1})" -f $_.FriendlyName, $Matches[1] } } |
                Sort-Object -Unique |
                ForEach-Object { Write-Host "    8BitDo USB device: $_" }
            $previous = $text
        }
        Start-Sleep -Seconds 1
    }
}

# ---------------- Main program ----------------
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\BigPictureAutoSwitch', [ref]$createdNew)
if (-not $createdNew) { return }   # another copy is already running

function Test-SteamRunning {
    return [bool](Get-Process steam -ErrorAction SilentlyContinue)
}

function Get-SteamPath {
    $exe = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamExe
    if ($exe -and (Test-Path $exe)) { return $exe }
    return $null
}

# Steam has finished loading (a user is signed in)
function Test-SteamReady {
    return [bool](Get-ItemProperty 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction SilentlyContinue).ActiveUser
}

function Test-GameRunning {
    if (-not (Test-SteamRunning)) { return $false }
    return [bool](Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).RunningAppID
}

function Invoke-ControllerOn {
    if (Test-GameRunning) { Write-Log 'Controller on, but a game is running: doing nothing.'; return }
    if ($SwitchToTV) {
        Start-Process "$env:SystemRoot\System32\DisplaySwitch.exe" -ArgumentList '/external'
        Start-Sleep -Seconds 4
    }
    $exe = Get-SteamPath
    if (-not (Test-SteamRunning) -and $exe) {
        Write-Log 'Controller on and Steam closed: starting Steam in Big Picture.'
        Start-Process $exe -ArgumentList '-bigpicture'
    } else {
        Write-Log 'Controller on: opening Big Picture.'
        Start-Process 'steam://open/bigpicture'
    }
}

function Invoke-ControllerOff {
    if ($OnPowerOff -eq 'Nothing') { return }
    if (Test-SteamRunning) {
        $exe = Get-SteamPath
        if ($OnPowerOff -eq 'CloseSteam' -and $exe) {
            Write-Log 'Controllers off: closing Steam.'
            Start-Process $exe -ArgumentList '-shutdown'
        } else {
            Write-Log 'Controllers off: leaving Big Picture.'
            Start-Process 'steam://close/bigpicture'
        }
    }
    if ($SwitchToTV) { Start-Process "$env:SystemRoot\System32\DisplaySwitch.exe" -ArgumentList '/internal' }
}

Write-Log 'Watching for controllers...'
$active = $false              # at least one controller is on
$offSince = $null
$steamWasRunning = Test-SteamRunning
$steamStartedAt = $null       # Steam was opened while a controller was already on
$offPending = $false          # waits for a running game to close
while ($true) {
    try {
        $hasController = (Get-Controllers).Count -gt 0
        $steam = Test-SteamRunning

        if ($hasController) {
            $offSince = $null
            $offPending = $false
            if (-not $active) { $active = $true; Invoke-ControllerOn }
            elseif ($steam -and -not $steamWasRunning) { $steamStartedAt = Get-Date }
        }
        elseif ($active) {
            if ($null -eq $offSince) { $offSince = Get-Date }
            elseif (((Get-Date) - $offSince).TotalSeconds -ge $OffDelaySeconds) {
                $active = $false
                $steamStartedAt = $null
                $offPending = $true
            }
        }

        # Wait for Steam to load before asking for Big Picture
        if ($steamStartedAt) {
            $elapsed = ((Get-Date) - $steamStartedAt).TotalSeconds
            if (-not $steam) { $steamStartedAt = $null }
            elseif (($elapsed -ge 5 -and (Test-SteamReady)) -or $elapsed -ge 90) {
                if (-not (Test-GameRunning)) {
                    Write-Log 'Steam started with a controller on: switching to Big Picture.'
                    Start-Process 'steam://open/bigpicture'
                }
                $steamStartedAt = $null
            }
        }

        if ($offPending -and -not (Test-GameRunning)) {
            $offPending = $false
            Invoke-ControllerOff
        }
        $steamWasRunning = $steam
    } catch {
        Write-Log "Error: $($_.Exception.Message)"
        Start-Sleep -Seconds 5
    }
    Start-Sleep -Seconds 1
}
