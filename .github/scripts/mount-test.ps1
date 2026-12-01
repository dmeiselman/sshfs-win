# Mounts \\sshfs.k\<user>@<host> (or another -Class) with an installed SSHFS-Win and exercises file operations.
# Core checks must pass; "probe" checks track known upstream issues and only report.
#
#   mount-test.ps1 [-Mode direct|netuse] [-Drive Z:] [-RemoteHost localhost] [-User $env:USERNAME]
#
# direct: runs `sshfs-win svc` as the current user (no launcher).
# netuse: goes through `net use` -> WinFsp network provider -> launcher (as users do).
param(
    [ValidateSet('direct', 'netuse')] [string]$Mode = 'direct',
    [string]$Drive = 'Z:',
    [string]$RemoteHost = 'localhost',
    [string]$User = $env:USERNAME,
    [string[]]$ExtraArgs = @(),   # appended to `sshfs-win svc` (direct mode), e.g. -o directport=7000
    [string]$Label = '',
    [string]$ExpectFile = '',     # file that must be visible in the mounted root (proves which server we reached)
    [string[]]$KnownFailures = @(), # check names expected to fail with this server (reported, not counted)
    [ValidateSet('sshfs', 'sshfs.r', 'sshfs.k', 'sshfs.kr')] [string]$Class = 'sshfs.k',
    [string]$Password = '',       # netuse only: password for the password classes (sshfs, sshfs.r)
    [switch]$NoRemoteUser,        # \\sshfs.k\HOST form (needed with -o directport, which resolves the whole name)
    [string]$LogDir = $(if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() })
)
$ErrorActionPreference = 'Stop'

$installDir = $null
foreach ($k in 'HKLM:\SOFTWARE\SSHFS-Win', 'HKLM:\SOFTWARE\WOW6432Node\SSHFS-Win') {
    $v = (Get-ItemProperty $k -ErrorAction SilentlyContinue).InstallDir
    if ($v) { $installDir = $v; break }
}
if (-not $installDir) { $installDir = 'C:\Program Files\SSHFS-Win\' }
$sshfsWin = Join-Path $installDir 'bin\sshfs-win.exe'
if (-not (Test-Path $sshfsWin)) { throw "sshfs-win.exe not found at $sshfsWin" }

$unc = if ($NoRemoteUser) { "\\$Class\$RemoteHost" } else { "\\$Class\$User@$RemoteHost" }
$stderrLog = Join-Path $LogDir "sshfs-$Mode$Label.stderr.log"
$proc = $null

function Wait-Drive([int]$Seconds) {
    for ($i = 0; $i -lt $Seconds; $i++) {
        if (Test-Path "$Drive\") { return $true }
        if ($proc -and $proc.HasExited) { return $false }
        Start-Sleep 1
    }
    return $false
}

# Free the letter if it holds a leftover SSHFS mapping (e.g. a remembered `net use`
# from an earlier run or another user); refuse anything else.
$mapping = Get-CimInstance Win32_NetworkConnection -ErrorAction SilentlyContinue |
    Where-Object { $_.LocalName -eq $Drive }
if ($mapping -and $mapping.RemoteName -like '\\sshfs*') {
    Write-Host "removing leftover mapping $Drive -> $($mapping.RemoteName)"
    net use $Drive /delete /y 2>&1 | Write-Host
}
if (Test-Path "$Drive\") { throw "drive $Drive is already in use (stale mount from an earlier test?)" }
$before = @(Get-Process sshfs -ErrorAction SilentlyContinue | ForEach-Object Id)
Write-Host "== mounting $unc on $Drive ($Mode)"
try {   # everything after starting the mount: the finally block always unmounts
if ($Mode -eq 'direct') {
    $svcArgs = @('svc', $unc.Substring(1), $Drive, $User)
    if ($env:SSHFS_TEST_DEBUG) { $svcArgs += '-odebug,sshfs_debug' }
    $svcArgs += $ExtraArgs
    $proc = Start-Process $sshfsWin -ArgumentList $svcArgs `
        -RedirectStandardError $stderrLog -RedirectStandardOutput "$stderrLog.out" -PassThru -WindowStyle Hidden
} else {
    # With a timeout: a broken launcher handshake (e.g. the password protocol) blocks
    # net use forever instead of failing.
    $nuArgs = @('use', $Drive, $unc)
    if ($Password) { $nuArgs += @($Password, "/user:$User") }
    $nuOut = Join-Path $LogDir "netuse$Label.out"
    $nu = Start-Process net -ArgumentList $nuArgs -PassThru -NoNewWindow -RedirectStandardOutput $nuOut -RedirectStandardError "$nuOut.err"
    if (-not $nu.WaitForExit(90000)) {
        $nu | Stop-Process -Force
        throw "net use did not return within 90 s (launcher handshake hung)"
    }
    Get-Content $nuOut, "$nuOut.err" -ErrorAction SilentlyContinue | Write-Host
    if ($nu.ExitCode -ne 0) { throw "net use failed with $($nu.ExitCode)" }
}
if (-not (Wait-Drive 45)) {
    if (Test-Path $stderrLog) { Get-Content $stderrLog | Write-Host }
    throw "drive $Drive did not appear"
}
Write-Host "mounted"
# Which account serves the mount? (net use goes through the WinFsp launcher.)
# Best effort: standard users get "Access denied" querying other users' or session-0
# processes, which must not abort the test. Only the explicit check below may fail it.
$owners = @(Get-CimInstance Win32_Process -Filter "Name='sshfs.exe'" -ErrorAction SilentlyContinue | ForEach-Object {
    $o = $null
    try { $o = Invoke-CimMethod -InputObject $_ -MethodName GetOwner -ErrorAction Stop } catch { }
    if ($o -and $o.User) { "$($o.Domain)\$($o.User)" } else { 'unknown' } } | Sort-Object -Unique)
Write-Host "sshfs.exe runs as: $(if ($owners.Count) { $owners -join ', ' } else { 'not visible to this user' })"
if ($env:SSHFS_TEST_EXPECT_USER_OWNER -and $Mode -eq 'netuse') {
    # RunAs=".": every sshfs.exe serving the mount must belong to the user who mounted it.
    $bad = @($owners | Where-Object { ($_ -split '\\')[-1] -ne $env:USERNAME })
    if ($owners.Count -eq 0 -or $bad.Count) { throw "sshfs.exe runs as '$($owners -join ', ')', expected $env:USERNAME" }
}
if ($ExpectFile) {
    if (-not (Test-Path "$Drive\$ExpectFile")) {
        Get-ChildItem "$Drive\" | Select-Object -First 20 | Out-String | Write-Host
        throw "marker $ExpectFile not visible: not connected to the expected server"
    }
    Write-Host "marker $ExpectFile visible: connected to the expected server"
}

function Read-Shared([string]$Path) {
    # the log is still open for writing by sshfs
    $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
    try { (New-Object IO.StreamReader $fs).ReadToEnd() -split "`r?`n" } finally { $fs.Dispose() }
}

function LogSlice([scriptblock]$Op, [string]$What) {
    Start-Sleep -Milliseconds 500
    $n0 = if (Test-Path $stderrLog) { @(Read-Shared $stderrLog).Count } else { 0 }
    try { & $Op; Write-Host "$What ok" } catch { Write-Host "$What : $($_.Exception.Message)" }
    Start-Sleep -Milliseconds 1500
    if (Test-Path $stderrLog) {
        Write-Host "---- debug log during $What"
        @(Read-Shared $stderrLog) | Select-Object -Skip $n0 -First 120 | Write-Host
        Write-Host "---- end"
    }
}

if ($env:SSHFS_TEST_DIAG) {
    Write-Host "== diagnostics: drive root"
    Get-Item "$Drive\" | Format-List FullName, Attributes, Mode | Out-String | Write-Host
    icacls "$Drive\" 2>&1 | Write-Host
    $d = "$Drive\diag-$(Get-Random)"
    LogSlice { [IO.Directory]::CreateDirectory($d) | Out-Null } 'CreateDirectory'
    Write-Host "process default owner: $([Security.Principal.WindowsIdentity]::GetCurrent().Owner.Translate([Security.Principal.NTAccount]))"
    if (Test-Path $d) { Write-Host "== new dir (owner: $((Get-Acl $d).Owner))"; icacls $d 2>&1 | Write-Host }
    LogSlice { [IO.File]::WriteAllText("$d\f.txt", 'x') } 'WriteAllText'
    if (Test-Path "$d\f.txt") { Write-Host "== new file"; icacls "$d\f.txt" 2>&1 | Write-Host }
    try { Set-Content "$d\r1.txt" 'r' } catch { Write-Host "create r1.txt: $($_.Exception.Message)" }
    LogSlice { Rename-Item "$d\r1.txt" 'r2.txt' } 'Rename'
    Write-Host "after rename: r1=$(Test-Path "$d\r1.txt") r2=$(Test-Path "$d\r2.txt")"
    LogSlice { Remove-Item "$d\f.txt" } 'Delete'
    LogSlice { $o = cmd /c "mkdir `"$d`"" 2>&1 | Out-String; Write-Host "second mkdir says: $($o.Trim())" } 'SecondMkdir'
    Write-Host "== whoami"; whoami /user 2>&1 | Write-Host
}

$failures = New-Object System.Collections.Generic.List[string]
$probes = New-Object System.Collections.Generic.List[string]
function Check([string]$Name, [scriptblock]$Body, [switch]$Probe) {
    try {
        & $Body
        if ($KnownFailures -contains $Name) { Write-Host "PASS  $Name (listed as known failure: remove it from -KnownFailures)" }
        else { Write-Host "PASS  $Name" }
    } catch {
        if ($Probe) { Write-Host "PROBE-FAIL  $Name : $_"; $probes.Add($Name) }
        elseif ($KnownFailures -contains $Name) { Write-Host "KNOWN-FAIL  $Name : $_" }
        else { Write-Host "FAIL  $Name : $_"; $failures.Add($Name) }
    }
}

$root = "$Drive\sshfs-win-test-$(Get-Random)"
# (try started before mounting)
    Check 'mkdir' { New-Item -ItemType Directory $root | Out-Null; if (-not (Test-Path $root -PathType Container)) { throw 'missing' } }
    Check 'write+read small file' {
        Set-Content "$root\hello.txt" 'hello sshfs' -NoNewline
        if ((Get-Content "$root\hello.txt" -Raw) -ne 'hello sshfs') { throw 'content mismatch' }
    }
    Check 'append' {
        Add-Content "$root\hello.txt" ' again' -NoNewline
        if ((Get-Content "$root\hello.txt" -Raw) -ne 'hello sshfs again') { throw 'content mismatch' }
    }
    Check 'rename' {
        Rename-Item "$root\hello.txt" 'renamed.txt'
        if (-not (Test-Path "$root\renamed.txt") -or (Test-Path "$root\hello.txt")) { throw 'rename not visible' }
    }
    Check 'overwrite existing via move' {
        Set-Content "$root\a.txt" 'A'; Set-Content "$root\b.txt" 'B'
        Move-Item "$root\a.txt" "$root\b.txt" -Force
        if ((Get-Content "$root\b.txt" -Raw).Trim() -ne 'A') { throw 'overwrite failed' }
    }
    Check 'large file round-trip (32 MiB, sha256)' {
        $local = Join-Path ([IO.Path]::GetTempPath()) "big-$(Get-Random).bin"
        $bytes = New-Object byte[] (32MB); (New-Object Random 42).NextBytes($bytes)
        [IO.File]::WriteAllBytes($local, $bytes)
        Copy-Item $local "$root\big.bin"
        $a = (Get-FileHash $local).Hash; $b = (Get-FileHash "$root\big.bin").Hash
        Remove-Item $local
        if ($a -ne $b) { throw "hash mismatch $a vs $b" }
    }
    Check 'directory listing (500 files)' {
        New-Item -ItemType Directory "$root\many" | Out-Null
        1..500 | ForEach-Object { [IO.File]::WriteAllText("$root\many\f$_.txt", "$_") }
        $n = (Get-ChildItem "$root\many").Count
        if ($n -ne 500) { throw "listed $n of 500" }
    }
    Check 'delete file' {
        Remove-Item "$root\renamed.txt"
        if (Test-Path "$root\renamed.txt") { throw 'still present' }
    }
    Check 'unicode filename' {
        $u = "$root\$([char]0x00e9)t$([char]0x00e9)-$([char]0x6587)$([char]0x4ef6).txt"
        Set-Content $u 'u'; if (-not (Test-Path $u)) { throw 'not found after create' }
    }
    Check 'git init' -Probe {   # issue #53
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'git not installed' }
        $out = git init -q "$root\repo" 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { throw "git init exited $LASTEXITCODE`n$out" }
    }
    Check 'mkdir on existing dir reports exists (issue #472)' -Probe {
        # Win32 CreateDirectory must fail with ERROR_ALREADY_EXISTS, not ACCESS_DENIED.
        # (.NET's Directory.CreateDirectory hides the error, so use cmd's mkdir.)
        $out = cmd /c "mkdir `"$root`"" 2>&1 | Out-String
        if ($out -notmatch 'already exists') { throw "second mkdir: $($out.Trim())" }
    }
    Check 'recursive delete' { Remove-Item $root -Recurse -Force; if (Test-Path $root) { throw 'still present' } }
} finally {
    Write-Host "== unmounting"
    if ($Mode -eq 'direct') {
        # sshfs-win execs sshfs.exe, which Cygwin runs as a separate Windows process:
        # stop both, then wait for the drive to go away.
        Get-Process sshfs -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.Id } | Stop-Process -Force
        if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
        for ($i = 0; $i -lt 20 -and (Test-Path "$Drive\"); $i++) { Start-Sleep 1 }
        if (Test-Path "$Drive\") { Write-Host "WARNING: $Drive still mounted after stopping sshfs" }
    } else {
        net use $Drive /delete /y 2>&1 | Write-Host
    }
    if (Test-Path $stderrLog) { Write-Host "== sshfs stderr (tail; full log in artifacts)"; Get-Content $stderrLog | Select-Object -Last 40 | Write-Host }
}

Write-Host ""
Write-Host "core failures: $($failures.Count)  probe failures (known issues): $($probes.Count)"
if ($probes.Count) { Write-Host "probes failing: $($probes -join ', ')" }
if ($failures.Count) { throw "mount test failed: $($failures -join ', ')" }
exit 0   # don't let a probe's native exit code (e.g. git) decide the result
