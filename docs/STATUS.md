# Fork status and handover notes

Unofficial fork of [winfsp/sshfs-win](https://github.com/winfsp/sshfs-win) at
[dmeiselman/sshfs-win](https://github.com/dmeiselman/sshfs-win). The goal is bug fixes and modernization,
tested internally, then offered upstream as small pull requests. The product identity stays **SSHFS-Win**;
fork builds are labelled "unofficial build" at build time (see "Unofficial builds" below).

Last updated: 2026-12-01. Per-issue status lives in [`triage/`](triage/README.md).

## Branches

| Branch | Purpose | State |
|---|---|---|
| `master` | Mirror of upstream | Untouched |
| `main` | Integration branch: everything finished | **6cb8294**, CI green; password classes hang (see `fix/password-class`) |
| `fix/password-class` | Starter passes the launcher's stdin/stdout pipes through (password protocol) | **cc46d63**, CI running |
| `test/password-baseline` | Control: `main` + the password-class CI test only; must fail | **fb39c42** |
| `release/2026.1-rc1` | RC1 prep: unofficial labels as build defaults, in-place upgrades (#360), upgrade CI test, release notes | **60baf53**; c128ef7 CI green (run 46587687787); on hold until the password fix is merged and the branch rebased |
| `docs/triage` | These docs + upstream issue snapshot; `main` merged in, so it differs from `main` only by docs | Separate on purpose |

Merged and deleted: `security/runas-user` (main d49ff5e), `fix/idmap-user-chown` (main 24b6b9e), `test/idmap-baseline`
(control run: failed as required), `ci/*`. Deleted earlier (2026-12-01, by Daniel's homelab session): the five branches
that carried the bad 3.7.1 gitlink `c7cbf41` and were fully merged (`deps/sshfs-3.7.7`, `fix/create-chown`,
`reliability/keepalive-defaults`, `security/host-key-verification`, `security/validate-host`).

### What `main` contains, compared with upstream `master`
- **sshfs 3.7.1 → 3.7.7** (submodule). Fixes #53 (`git init`) and #472 (mkdir on an existing directory) via
  upstream `dfd4cba`, plus about 109 upstream commits. `patches/30` was dropped because it's upstream now.
- **`patches/40-chown.patch`**: chown returns ENOSYS for `idmap=none`, and for `idmap=user` unless it targets the mapped user (#106). Fixes "access denied" on create for
  elevated admins (#101, #186, #244, #322, #353, #381).
- **`sshfs-win.c`**:
  - host-key verification: `accept-new` plus the user's `known_hosts`; registry `HostKeyChecking` overrides it (#249);
  - user@host and port validation (option injection);
  - keepalive defaults (15 s × 3) and `reconnect` for key classes; registry `Reconnect=0` disables it (#214, #468, #470);
  - all standard OpenSSH identity files for `sshfs.k` (#210, #264);
  - launcher mounts run as the mapping user (`RunAs="."`, #440), via `sshfs-win-svc.exe` (below).
- **Installer**: `AllowSameVersionUpgrades="yes"` (same-version reinstall). Upgrading from another version is still
  refused on `main` (`MajorUpgrade Disallow="yes"`, "uninstall first", #360); allowed on `release/2026.1-rc1`.
- **Build**: `.gitattributes` (LF for patches and scripts), `meson setup`.
- **CI** (`.github/workflows/build.yml`):
  - MSI build;
  - smoke test, which also enforces `EXPECTED_SSHFS_VERSION`;
  - a patch-placement check;
  - mount tests against Windows' OpenSSH sftp-server and a POSIX server (Cygwin sftp-server via `directport`);
  - the official 2021 release as a baseline;
  - host-key refusal, injection rejection, an ed25519-only mount, and the unofficial-label check.

### Mounting as the user (`RunAs`, merged)
- Sets `RunAs="."` on all 4 launcher classes and points them at **`sshfs-win-svc.exe`**, a native MinGW console
  starter (`sshfs-win-svc.c`).
- The WinFsp launcher allocates a hidden console for itself, and children inherit it. As the user, `sshfs-win`
  inheriting SYSTEM's console made Cygwin's `cons_master_thread` spin forever.
- The starter runs `sshfs-win.exe` in a new, hidden, user-owned console (`CREATE_NEW_CONSOLE` + `SW_HIDE`), in a
  new process group. It forwards the launcher's Ctrl+Break for a graceful unmount, and uses a kill-on-close job
  as the fallback.
- Std handles: on `main` (bd09a89/de8f36d) they are not passed through, and that breaks the password classes (the
  launcher sends the password on stdin and waits for "OK"/"KO" on stdout). `fix/password-class` (cc46d63) passes
  the launcher's stdin/stdout pipes through while keeping the new hidden console. What the VM actually showed
  about consoles: `sshfs` breaks (socketpair to ssh dies, "Software caused connection abort") whenever Cygwin has
  to create its own console (`conhost … -ForceV1`), i.e. when `sshfs-win` ends up with no usable console
  (4f2e2e6 GUI build; c63c5de `CREATE_NO_WINDOW` from a console-less parent). It works whenever Windows creates
  the console (`conhost 0x4`). Whether pipe std handles plus a Windows-made console are fine is what cc46d63's
  CI and VM runs must show.
- Building needs Cygwin `mingw64-x86_64-gcc-core`.
- Verified: CI (`net use` mounts run as the user). Win11 VM:
  - cold first launch after a reboot mounts with no spin (57fe2f1 hidden-console variant, bd09a89, de8f36d);
    before, the first launch spun in Cygwin's `fhandler_console::cons_master_thread` (symbolized from a full dump);
  - graceful unmount in 0.6 s with "service stopped" logged (bd09a89; 57fe2f1 needed a 5 s hard kill);
  - `net use` mounts run as the mapping user (admin elevated, admin non-elevated, standard user);
  - password classes hang (see above).

## Test environments

- **GitHub Actions** on `windows-latest`. Logs are readable with `gh`; artifact downloads are blocked by this
  session's proxy.
- **Win11 VM** `win11-sshfs-pipeline` (DESKTOP-053MGFU, 10.88.88.151, XCP-ng):
  - accounts `daniel` (admin) and `sshtest` (standard);
  - driven over SSH by Daniel's homelab Claude session ("Win11 VM SSH setup for pipeline",
    `session_01AoMANNFXNvttcqZymhqQeV`). Claude Remote Control into the VM doesn't work from cloud sessions;
  - XCP-ng snapshots `02-ssh-key-ready`, `03-toolchain-pre-winfsp`, `04-pre-campaign`, `05-rc-gate-tested`
    (RC1 c128ef7 installed, test keys in place);
  - WinFsp 2.2.26323; Cygwin at `C:\cygwin64` (not on PATH; build with a clean PATH) incl.
    `mingw64-x86_64-gcc-core` and `cygwin-debuginfo`; WiX 3.14 in `C:\wix`; scripts in `C:\dev\scripts`,
    logs in `C:\dev\logs\campaign`, MSIs in `C:\dev\dl`;
  - both accounts currently use the TrueNAS test key as `id_rsa` (originals kept as `id_rsa.localhost-bak`);
  - a cold-start test needs a reboot and Daniel signing in over RDP (the RunAs launch runs from a scheduled task
    in his interactive session); building on the VM runs Cygwin as `daniel`, so reboot after a build.
- **Linux SFTP target**: `sshfstest@10.88.88.106`, a non-production TrueNAS 27.0.0-RC.1 VM, key-only login (RSA and
  ed25519 test keys). ZFS snapshot `sftptest/sshfs@baseline`, rolled back before every run. **Never test against
  the production TrueNAS.**
  - TrueNAS 27 has no REST API; it's driven via JSON-RPC (`wss://…/api/current`).
  - The user's keys are stored in `~/.ssh/authorized_keys` inside the rolled-back dataset (see Lessons).
  - Password-class tests: password login is enabled only for the test (`ssh.update passwordauth` **and** the
    per-user `ssh_password_enabled`; both are needed), then disabled again and verified.

## Verified results (main, sshfs 3.7.7, real Linux server)
- 12/12 checks for `daniel` elevated, `daniel` non-elevated and `sshtest`, both direct and via `net use`, on main
  d302b25 (pre-RunAs) and again on de8f36d (= main 6cb8294 product code, `net use` as the mapping user).
- Password class (`\\sshfs\`, Credentials=1): 12/12 as SYSTEM and with `RunAs="."` on main **d302b25** (no
  starter). On de8f36d / main 6cb8294 it **hangs** (see Open work 0).
- The last official release, **v3.7.21011** (bundles sshfs 3.7.1), as elevated `daniel` against the same server:
  6 of 12 core checks fail with "access denied" (mkdir, write+read, append, overwrite-via-move, 500-file listing,
  unicode name), plus `git init` (#53) and second mkdir (#472); identical for direct and `net use` (as SYSTEM).
  v3.5.20357 (the earlier VM baseline, once mislabelled "2021") fails the same way.
- #106 on real Windows: SSHFS-Win Manager-style `sshfs.exe -oidmap=user …` as elevated `daniel`: main 6cb8294 creates
  files and directories (owned by the server user); pre-#106 main d302b25 gets "access denied".
- ed25519-only key (`id_rsa` moved aside): 12/12 direct and `net use`.
- Upgrade v3.7.21011 -> RC1 (CI artifact, c128ef7) with a drive mapped: msiexec exit 0 (not 3010) in 4 s, one
  installed product ("SSHFS-Win 2026.1 RC1 (unofficial build)", publisher "dmeiselman (unofficial build)"), new
  launcher config. The mapped drive keeps running the old code until re-mapped (Restart Manager logs that it shut
  down the apps holding files, but the old sshfs processes kept running); 17 in-use old files were moved to
  `C:\Config.Msi` as delete-on-reboot. Re-mapping works on the new code.
- **Password classes hang with the RunAs starter on main 6cb8294** (fix on `fix/password-class`; see Open work).
- 150 s network outage (OpenFlow drop on the hypervisor bridge): with keepalive (main d302b25), I/O blocks and
  then recovers about 2 s after the network returns. Without it, I/O errors start about 20 s in, ssh exits about
  100 s in, and the mount never recovers.
- Error 67: remounting the same UNC 0 ms after `net use /delete` failed 3 of 3 times (errors 64, 64, 67);
  250 ms or more always worked.
- Windows' own sftp-server can't rename or delete files with open handles; those checks are known failures
  only against that server.

## Open work (roughly in order)
0. `fix/password-class` (cc46d63): the starter passes the launcher's stdin/stdout pipes through (the password
   protocol: password on stdin, "OK"/"KO" on stdout). CI password-class test added; control `test/password-baseline`
   must fail. Then VM verification, merge, rebase the RC branch.
1. RC1: the VM part is done (suite on de8f36d, v3.7.21011 baseline, upgrade incl. a mapped drive). Remaining:
   rebase `release/2026.1-rc1` onto the password fix, re-run its CI, and a short VM re-check of the rebased RC
   artifact (password class, one key mount, upgrade). Then merge into `main` and push tag `v2026.1-rc1`
   (Daniel's go-ahead) -> CI drafts a prerelease. Release notes: "unmount drives before upgrading, or re-map
   afterwards".
2. Release decisions: code signing (builds are unsigned); x86 build (CI builds x64 only).
3. Deferred (Daniel, 2026-12-01): front-end testing on the VM. SSHFS-Win Manager runs `sshfs.exe` directly with
   `-oidmap=user -oStrictHostKeyChecking=no` and uses `wmic` (not installed on the VM's Windows 11 25H2; it's an
   optional capability); also NEO SSH-Win Manager, SiriKali, sshfs-win-tray (links in the README).
4. Next feature: Windows' own `ssh.exe` ("Tier 1"; RunAs is now in place) for Pageant and agent support (#78, #234).
5. Report upstream to WinFsp: error 67 remount race (`net use /delete` returns before the file system exits),
   `WNetGetResourceInformation` returning 67 for every sshfs UNC, and possibly giving RunAs processes their own
   console (would make `sshfs-win-svc.exe` unnecessary).
6. Optional: report the missing error handling in Cygwin's `cons_master_thread` writeback loop.
7. Offer upstream PRs, one per topic (not the fork-identity commit).

## Unofficial builds
On `release/2026.1-rc1` the Makefile defaults are publisher "dmeiselman (unofficial build)" and product version
"2026.1 RC1 (unofficial build)", so any build of the fork (CI, VM, from source) is labelled; a CI step checks the
installed product. On `main` (until RC1 merges) only CI applies the labels. That commit is fork-specific and stays
out of upstream PRs. The README carries an unofficial-fork notice; release notes live in `docs/release-notes/<tag>.md`.

## Lessons (mistakes made here, so they aren't repeated)
- **Submodules**: `git commit -a` after `git reset --hard` recorded a stale submodule (3.7.7 silently became
  3.7.1). Stage files explicitly, and check `git ls-tree HEAD sshfs`. CI now checks the sshfs version.
- **Patches**: `patch(1)` applied a hunk to the wrong function (`sshfs_chmod`) after upstream code moved.
  Anchor hunks on the function signature. CI checks placement.
- **CI tests**: prove a new test fails without the fix (control runs). Check which server a test actually
  reached (marker file). Unmount reliably between tests; Cygwin's exec leaves a separate `sshfs.exe` process.
- **YAML**: a ` #` in an unquoted YAML value starts a comment. Validate the parsed values, not just the syntax.
- **PowerShell steps**: the last native exit code becomes the step result; use an explicit `exit 0`.
- **Launcher `Stderr` with `RunAs="."`** makes every launch fail. Don't use it for RunAs diagnostics.
- **Confounds**: in probes, launch order matters (the first-launch effect). Vary one thing at a time.
- **Remote branch deletion** is blocked for the cloud session's git proxy. Daniel deletes branches, or his homelab
  session does it on his explicit request (it has `gh` admin rights).
- **Diff ranges**: `git diff main...branch` compares against the merge base, so a branch with an old merge base
  can look like it changes the submodule when it doesn't. Check `git ls-tree <ref> sshfs` directly.
- **Line endings**: `sshfs-win.wxs` is CRLF upstream; an LF rewrite made a 20-line change a whole-file diff.
  `*.wxs -text` now keeps it byte-exact. Check `git diff --stat` for surprise whole-file changes before merging.
- **Test helpers must not abort on diagnostics**: an informational owner lookup threw "Access denied" for a
  standard user and killed the test. Make diagnostics best effort; only explicit checks may fail.
- **Check what a baseline actually is**: the VM "2021 baseline" was v3.5.20357.
- **Test every launcher class**: the starter was validated only with key classes; the password class (stdin/stdout
  protocol) hung and only the VM's full suite caught it. CI now covers it.
- **TrueNAS test server**: user keys live in `~/.ssh/authorized_keys` inside the home dataset, so a snapshot rollback
  silently reverts them ("Permission denied (publickey)" is then not the build's fault).
