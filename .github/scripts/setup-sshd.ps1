# Sets up a local OpenSSH server (Win32-OpenSSH) for mount tests and a key pair for
# the current user at %USERPROFILE%\.ssh\id_rsa (the path sshfs.k expects).
# Intended for disposable CI runners / test VMs: it installs a service and edits ACLs.
param(
    [string]$OpenSshZip = ""   # optional pre-downloaded OpenSSH-Win64.zip
)
$ErrorActionPreference = 'Stop'

$sshDir = 'C:\Program Files\OpenSSH'
if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) {
    if (-not $OpenSshZip) {
        $OpenSshZip = Join-Path $env:RUNNER_TEMP 'OpenSSH-Win64.zip'
        gh release download --repo PowerShell/Win32-OpenSSH --pattern 'OpenSSH-Win64.zip' --output $OpenSshZip --clobber
        if ($LASTEXITCODE -ne 0) { throw "download of Win32-OpenSSH failed" }
    }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "openssh-$(Get-Random)"
    Expand-Archive $OpenSshZip -DestinationPath $tmp
    New-Item -ItemType Directory -Force $sshDir | Out-Null
    Copy-Item "$tmp\OpenSSH-Win64\*" $sshDir -Recurse -Force
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$sshDir\install-sshd.ps1"
    if ($LASTEXITCODE -ne 0) { throw "install-sshd.ps1 failed" }
}

# Use the OpenSSH that the sshd service runs from (the runner image may already
# have the Windows inbox OpenSSH server under System32).
$svcPath = (Get-CimInstance Win32_Service -Filter "Name='sshd'").PathName.Trim('"')
$sshDir = Split-Path $svcPath -Parent
Write-Host "using OpenSSH in $sshDir"
if ($env:GITHUB_ENV) { "SSH_BIN=$sshDir" | Add-Content $env:GITHUB_ENV }

# First start generates host keys and C:\ProgramData\ssh\sshd_config.
Start-Service sshd
Write-Host "sshd: $((Get-Service sshd).Status)"

# Client key for the current user, where sshfs.k looks for it.
$userSsh = Join-Path $env:USERPROFILE '.ssh'
New-Item -ItemType Directory -Force $userSsh | Out-Null
$key = Join-Path $userSsh 'id_rsa'
if (-not (Test-Path $key)) {
    cmd /c "`"$sshDir\ssh-keygen.exe`" -q -t rsa -b 3072 -N `"`" -f `"$key`""
    if ($LASTEXITCODE -ne 0) { throw "ssh-keygen failed" }
}

# Administrators authenticate via administrators_authorized_keys, which sshd only
# accepts when it is writable by Administrators/SYSTEM alone.
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
$authKeys = if ($isAdmin) { 'C:\ProgramData\ssh\administrators_authorized_keys' } else { Join-Path $userSsh 'authorized_keys' }
Get-Content "$key.pub" | Add-Content $authKeys
if ($isAdmin) {
    icacls $authKeys /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
}
Write-Host "authorized key installed in $authKeys"

# Sanity check with the Windows client.
& "$sshDir\ssh.exe" -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o BatchMode=yes `
    -i $key "$env:USERNAME@localhost" "echo ssh-ok"
if ($LASTEXITCODE -ne 0) { throw "ssh login to localhost failed" }
