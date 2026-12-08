# Kili installer for Windows. Run by the member's own Claude Code (see AGENTS.md next to this file),
# or by hand:
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Mode install
#
# Modes:
#   check    report what is installed and what is available; changes nothing
#   install  install Kili if it is missing (same as update when it is there)
#   update   install the newest Kili over the old one
#   fix      reinstall the newest Kili even if the version is current, then run the health checks
#
# What it touches: only the Kili program folder (through Kili's own setup) and a download folder in
# %TEMP%. It never reads, moves or deletes the member's projects (Documents\Kili,
# Documents\AI Video Studio) or Kili's settings and Skool sign-in (%APPDATA%\Kili).
# It never ends a running Kili: it asks the member to close it.
#
# Output: one "KILI: key=value" line per fact, for the agent to read. Exit codes:
#   0 done / nothing to do, 2 the member must act (close Kili, connect, approve), 1 failed.

param(
  [ValidateSet('check', 'install', 'update', 'fix')]
  [string]$Mode = 'check',
  [string]$Base = 'https://get.kiliaistudio.com'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Say([string]$k, [string]$v) { Write-Output ("KILI: {0}={1}" -f $k, $v) }
function Stop-With([int]$code, [string]$msg) { Say 'result' $msg; exit $code }

# ---------------------------------------------------------------- system
$os = [Environment]::OSVersion.Version
if (-not [Environment]::Is64BitOperatingSystem) { Stop-With 1 'unsupported: Kili needs 64-bit Windows' }
if ($os.Major -lt 10) { Stop-With 1 'unsupported: Kili needs Windows 10 or 11' }
Say 'windows' ("{0}.{1}.{2}" -f $os.Major, $os.Minor, $os.Build)

# ---------------------------------------------------------------- installed Kili
# Kili's setup (per user) writes an uninstall entry under HKCU; a per-machine install would be in HKLM.
function Get-KiliInstall {
  $roots = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
  )
  foreach ($r in $roots) {
    $items = Get-ItemProperty $r -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match '^Kili(\s|$)' }
    foreach ($i in $items) {
      $dir = $i.InstallLocation
      if (-not $dir -and $i.UninstallString) {
        $u = ($i.UninstallString -replace '^"([^"]+)".*$', '$1')
        $dir = Split-Path $u -Parent
      }
      if (-not $dir -and $i.DisplayIcon) { $dir = Split-Path (($i.DisplayIcon -split ',')[0].Trim('"')) -Parent }
      $exe = if ($dir) { Join-Path $dir 'Kili.exe' } else { $null }
      return [pscustomobject]@{ Version = $i.DisplayVersion; Dir = $dir; Exe = $exe; ExeOk = ($exe -and (Test-Path $exe)) }
    }
  }
  return $null
}

$inst = Get-KiliInstall
if ($inst) {
  Say 'installed' $inst.Version
  Say 'install_dir' $inst.Dir
  Say 'exe_present' ([string][bool]$inst.ExeOk)
} else {
  Say 'installed' 'none'
}

# ---------------------------------------------------------------- what is available
try {
  $latest = Invoke-RestMethod -Uri "$Base/latest.json" -UseBasicParsing -TimeoutSec 30 -Headers @{ 'Cache-Control' = 'no-cache' }
} catch {
  Stop-With 2 "offline: could not read $Base/latest.json ($($_.Exception.Message)). Check the internet connection, VPN or firewall."
}
if (-not $latest.version -or -not $latest.file -or -not $latest.sha256) { Stop-With 1 'bad_manifest: latest.json is missing version, file or sha256' }
Say 'available' $latest.version

$running = @(Get-Process -Name 'Kili' -ErrorAction SilentlyContinue)
Say 'kili_running' ([string]($running.Count -gt 0))

# Claude Code or Codex: Kili's videos are written by the member's own agent. Kili's Setup screen
# signs it in; here we only report whether a command line is there.
$claude = Get-Command claude -ErrorAction SilentlyContinue
$codex = Get-Command codex -ErrorAction SilentlyContinue
Say 'claude_code' ($(if ($claude) { 'found' } else { 'missing' }))
Say 'codex' ($(if ($codex) { 'found' } else { 'missing' }))

foreach ($h in @('www.skool.com', 'claude.ai')) {
  $ok = $false
  try { $ok = (Test-NetConnection $h -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue) } catch {}
  Say ("reach_" + $h) ([string]$ok)
}

if ($Mode -eq 'check') {
  $state = if (-not $inst) { 'not_installed' } elseif (-not $inst.ExeOk) { 'broken' } elseif ([version]$inst.Version -lt [version]$latest.version) { 'update_available' } else { 'up_to_date' }
  Stop-With 0 $state
}

# ---------------------------------------------------------------- decide
$needInstall = $true
if ($Mode -ne 'fix' -and $inst -and $inst.ExeOk -and $inst.Version -and ([version]$inst.Version -ge [version]$latest.version)) {
  $needInstall = $false
}
if (-not $needInstall) { Stop-With 0 "up_to_date: Kili $($inst.Version) is the newest" }

if ($running.Count -gt 0) {
  Stop-With 2 'close_kili: Kili is open. Ask the member to close Kili (check that no video is building), then run this again.'
}

# ---------------------------------------------------------------- download + verify
$dl = Join-Path $env:TEMP 'kili-setup'
New-Item -ItemType Directory -Force -Path $dl | Out-Null
$setup = Join-Path $dl $latest.file
$url = if ($latest.url) { $latest.url } else { "$Base/download/$($latest.file)" }
# The setup comes from our own site or from the kili-releases repo on GitHub, over HTTPS only.
$u = [uri]$url
if ($u.Scheme -ne 'https' -or -not ($u.Host -eq ([uri]$Base).Host -or ($u.Host -eq 'github.com' -and $u.AbsolutePath -match '^/[^/]+/kili-releases/releases/download/'))) {
  Stop-With 1 "bad_url: latest.json points at $url, which is not Kili's download site. Nothing was installed."
}
Say 'download' $url
try {
  Invoke-WebRequest -Uri $url -OutFile $setup -UseBasicParsing -TimeoutSec 1800
} catch {
  Stop-With 2 "download_failed: $($_.Exception.Message)"
}
$hash = (Get-FileHash -Algorithm SHA256 -Path $setup).Hash.ToLowerInvariant()
if ($hash -ne ([string]$latest.sha256).ToLowerInvariant()) {
  Remove-Item $setup -Force -ErrorAction SilentlyContinue
  Stop-With 1 "hash_mismatch: the download is damaged or not the real Kili setup (got $hash). Nothing was installed."
}
if ($latest.size -and ((Get-Item $setup).Length -ne [int64]$latest.size)) {
  Remove-Item $setup -Force -ErrorAction SilentlyContinue
  Stop-With 1 'size_mismatch: the download is incomplete. Nothing was installed.'
}
Say 'sha256' 'ok'
Unblock-File -Path $setup -ErrorAction SilentlyContinue

# ---------------------------------------------------------------- install
# Kili's setup installs for the current user (no admin). /S = silent. It keeps %APPDATA%\Kili and
# the projects; an update replaces only the program files.
Say 'installing' $latest.version
$p = Start-Process -FilePath $setup -ArgumentList '/S' -PassThru -Wait
if ($p.ExitCode -ne 0) { Stop-With 1 "setup_failed: Kili setup exited with code $($p.ExitCode)" }

$after = Get-KiliInstall
if (-not $after -or -not $after.ExeOk) { Stop-With 1 'not_found_after_install: setup finished but Kili.exe is not there' }
Say 'installed_now' $after.Version
if ($after.Version -and ([version]$after.Version -lt [version]$latest.version)) { Stop-With 1 "old_version_after_install: still $($after.Version)" }
Remove-Item $setup -Force -ErrorAction SilentlyContinue

# Windows SmartScreen may warn on the first start while Kili is not code-signed:
# "More info" -> "Run anyway". That is the member's choice; this script does not change it.
Stop-With 0 "ok: Kili $($after.Version) is installed at $($after.Dir)"
