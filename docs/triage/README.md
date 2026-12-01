# Upstream issue triage (winfsp/sshfs-win)

Snapshot of the upstream issue tracker, taken 2026-12-01T05:45Z (see `SNAPSHOT`), with each issue's status in this fork.
Use it to find what our branches already address, to choose what to work on next, and later for
release notes and upstream PRs.

| File | Contents |
|---|---|
| `issues.tsv` | Every upstream issue: state, dates, 👍, comments, keyword themes, **fork_status**, title. Regenerated. |
| `prs.tsv` | Every upstream pull request. Regenerated. |
| `fork-status.tsv` | **Hand-curated**: status, branch and evidence per issue. Edit this file, not `issues.tsv`. |
| `SNAPSHOT` | Time of the last refresh. |

Refresh with `tools/triage/refresh.sh` (needs an authenticated `gh` and `jq`); it joins `fork-status.tsv` in.

## Status in this fork

Status values, strongest first:
- **fixed**: the root cause is fixed on `main`, and CI tests it.
- **fixed-pending**: fixed and CI-tested on a branch that hasn't been merged yet.
- **likely-fixed**: the report matches a root cause we fixed and tested, but the reporter hasn't confirmed.
- **possibly-fixed**: plausible, untested.
- **mitigated**: the effect is reduced, not eliminated.
- **partial**: part of the report is fixed.
- **in-progress**: being worked on (see the branch).
- **planned**: on the roadmap; depends on other work.
- **by-design**: the behaviour is intentional.
- **investigating** / **investigated**: we have findings, but no fix.
- **not-fixed**: confirmed still present.
- **open**: no action from us.

The evidence for each entry is in `fork-status.tsv`.

| Issue | Status | Branch | Title |
|---|---|---|---|
| [#53](https://github.com/winfsp/sshfs-win/issues/53) | fixed | main | git init failed with Permission denied |
| [#106](https://github.com/winfsp/sshfs-win/issues/106) | fixed | main | Access denied when writing to SSHFS mount on Windows 2012 |
| [#210](https://github.com/winfsp/sshfs-win/issues/210) | fixed | main | Does not work with id_ed25519 keys by default |
| [#249](https://github.com/winfsp/sshfs-win/issues/249) | fixed | main | sshfs-win not checking SSH host keys |
| [#264](https://github.com/winfsp/sshfs-win/issues/264) | fixed | main | id_ed25519 support in addition to id_rsa ? |
| [#297](https://github.com/winfsp/sshfs-win/issues/297) | fixed | main | Update SSHFS to latest upstream version (3.7.2) |
| [#425](https://github.com/winfsp/sshfs-win/issues/425) | fixed | main | sshfs version is too old. Please update to at least version 3.5.2 |
| [#436](https://github.com/winfsp/sshfs-win/issues/436) | fixed | main | New Release request using sshfs-3.7.3 - Addresses "Permission denied"  |
| [#440](https://github.com/winfsp/sshfs-win/issues/440) | fixed | main | Permission denied when creating files through `net use \\\\sshfs`  but |
| [#472](https://github.com/winfsp/sshfs-win/issues/472) | fixed | main | mkdir on existing directory fails with wrong error (access denied) |
| [#360](https://github.com/winfsp/sshfs-win/issues/360) | fixed-pending | release/2026.1-rc1 | no way to uninstall sshfs-win prior install new release |
| [#101](https://github.com/winfsp/sshfs-win/issues/101) | likely-fixed | main | You do not have permission to access... error when trying to browse SS |
| [#186](https://github.com/winfsp/sshfs-win/issues/186) | likely-fixed | main | Random "Access denied" message creating files or directories when run  |
| [#244](https://github.com/winfsp/sshfs-win/issues/244) | likely-fixed | main | Connect to win10: Can read/write, but cannot rename/delete (however, C |
| [#322](https://github.com/winfsp/sshfs-win/issues/322) | likely-fixed | main | When running with administrative privileges, creating a file with some |
| [#353](https://github.com/winfsp/sshfs-win/issues/353) | likely-fixed | main | Consistent  permission denied issue |
| [#381](https://github.com/winfsp/sshfs-win/issues/381) | likely-fixed | main | Copy file hierarchy to mounted volume fails to create directory, but i |
| [#455](https://github.com/winfsp/sshfs-win/issues/455) | likely-fixed | main | Unable to connect to FreeBSD servers specifically |
| [#296](https://github.com/winfsp/sshfs-win/issues/296) | possibly-fixed | main | Can't connect to a SSH server using secure cipher settings |
| [#214](https://github.com/winfsp/sshfs-win/issues/214) | mitigated | main | sshfs-win stops working, randomly, requires restart of winFSB service  |
| [#468](https://github.com/winfsp/sshfs-win/issues/468) | mitigated | main | Drive randomly unmounting and losing connection |
| [#470](https://github.com/winfsp/sshfs-win/issues/470) | mitigated | main | Question: Automatically reconnect mounted drive after Win11 power savi |
| [#68](https://github.com/winfsp/sshfs-win/issues/68) | partial | main | Different permissions when creating directories compared to SSH shell  |
| [#78](https://github.com/winfsp/sshfs-win/issues/78) | planned | - | Include support for Pageant |
| [#234](https://github.com/winfsp/sshfs-win/issues/234) | planned | - | Pagent ssh agent support. |
| [#484](https://github.com/winfsp/sshfs-win/issues/484) | by-design | main | -o reconnect hangs with password_stdout: closed stdout is reused as PT |
| [#155](https://github.com/winfsp/sshfs-win/issues/155) | investigated | - | System error 67 when attempting to mount |
| [#384](https://github.com/winfsp/sshfs-win/issues/384) | investigated | - | System error 67 has occurred |
| [#459](https://github.com/winfsp/sshfs-win/issues/459) | investigated | - | System error 67 has occurred on Windows 11 24h2 |
| [#467](https://github.com/winfsp/sshfs-win/issues/467) | investigated | - | System Error 67 Windows 11 25h2 |
| [#291](https://github.com/winfsp/sshfs-win/issues/291) | not-fixed | - | Legacy KexAlgorithims |
| [#347](https://github.com/winfsp/sshfs-win/issues/347) | open | - | Looking for co-maintainer |

Corrections, recorded deliberately:
- #53 and #472 were marked fixed, then retracted, then confirmed fixed. The first "fixed" came from a sshfs 3.7.7
  build in which a patch had landed in the wrong function (`sshfs_chmod`). The retraction came from builds that
  had silently reverted to sshfs 3.7.1 (a submodule accident).
- The final confirmation is from a correct 3.7.7 build (main `d302b25`). CI now verifies both patch placement and
  the bundled sshfs version.

## Upstream at a glance

- 445 issues (302 open, 143 closed) and 31 pull requests.
- 78 open issues have no comments.
- Last release: v3.7.21011 (2021-01-11). The maintainer asked for co-maintainers in 2022 (#347).
- Since 2021, merged PRs are documentation and registry tweaks only.
- The maintainer commented on new issues as follows, by the year the issue was opened: 2021: 16, 2022: 3, 2023: 0, 2024: 3, 2025: 1, 2026: 0.
- WinFsp itself is actively maintained; its latest release is v2.2 (2026).

### Issues opened and closed per year

| Year | Opened | Closed |
|---|---|---|
| 2016 | 5 | 1 |
| 2017 | 14 | 7 |
| 2018 | 54 | 20 |
| 2019 | 60 | 27 |
| 2020 | 115 | 36 |
| 2021 | 62 | 25 |
| 2022 | 43 | 8 |
| 2023 | 36 | 4 |
| 2024 | 32 | 11 |
| 2025 | 14 | 2 |
| 2026 | 10 | 2 |

### Open issues by theme (keyword heuristic on titles; an issue can have several themes)

| Theme | Open issues |
|---|---|
| permissions | 56 |
| mapping | 50 |
| auth | 34 |
| ssh-config | 24 |
| stability | 21 |
| install-build | 19 |
| names-links | 16 |
| performance | 11 |

### Most-upvoted open issues

| Issue | 👍 | Comments | Fork status | Title |
|---|---|---|---|---|
| [#214](https://github.com/winfsp/sshfs-win/issues/214) | 10 | 8 | mitigated | sshfs-win stops working, randomly, requires restart of winFSB service  |
| [#234](https://github.com/winfsp/sshfs-win/issues/234) | 9 | 7 | planned | Pagent ssh agent support. |
| [#210](https://github.com/winfsp/sshfs-win/issues/210) | 9 | 2 | fixed | Does not work with id_ed25519 keys by default |
| [#79](https://github.com/winfsp/sshfs-win/issues/79) | 9 | 2 | — | Support for Keyboard-Interactive Authentication? |
| [#347](https://github.com/winfsp/sshfs-win/issues/347) | 9 | 1 | open | Looking for co-maintainer |
| [#457](https://github.com/winfsp/sshfs-win/issues/457) | 8 | 4 | — | Workarounds for getting private key access to remote host file systems |
| [#9](https://github.com/winfsp/sshfs-win/issues/9) | 7 | 32 | — | Symlinks do not work |
| [#53](https://github.com/winfsp/sshfs-win/issues/53) | 7 | 16 | fixed | git init failed with Permission denied |
| [#78](https://github.com/winfsp/sshfs-win/issues/78) | 6 | 6 | planned | Include support for Pageant |
| [#444](https://github.com/winfsp/sshfs-win/issues/444) | 6 | 2 | — | Potential Fixes for "Network Name cannot be found" with sshfs.k |
| [#59](https://github.com/winfsp/sshfs-win/issues/59) | 5 | 40 | — | Intensive I/O causes resource unavailable |
| [#166](https://github.com/winfsp/sshfs-win/issues/166) | 5 | 15 | — | SSHFS over jumphost fails |
| [#10](https://github.com/winfsp/sshfs-win/issues/10) | 5 | 13 | — | .ssh/config does not appear to be used |
| [#238](https://github.com/winfsp/sshfs-win/issues/238) | 5 | 5 | — | When copying files to remote system, always says they all exist (and 0 |
| [#320](https://github.com/winfsp/sshfs-win/issues/320) | 5 | 2 | — | Implement SSH Config Support |

## Root causes found so far

1. **Elevated-admin "access denied" on create** (`patches/40-chown.patch`, on main). Windows makes
   `BUILTIN\Administrators` the default owner for elevated processes. WinFsp then calls `chown` after the
   create, and sshfs forwarded that meaningless local uid to the server. A normal user's server refuses it
   ("denied", but the file exists). A root server accepts it (files owned by uid 544, #68).
   The same symptom with `-o idmap=user` (#106) is fixed too: chown to anything but the mapped user returns ENOSYS.
2. **Second mkdir gives "access denied"** (#53, #472). SFTPv3 has no "already exists" status, so the server's
   generic FAILURE became EPERM/ACCESS_DENIED. Fixed by sshfs 3.7.7 (upstream `dfd4cba` maps it to EEXIST).
3. **No host key verification** (#249): `StrictHostKeyChecking=no` + `/dev/null` known_hosts. Fixed on main
   (`accept-new` + the user's `known_hosts`).
4. **Launcher mounts run as SYSTEM** (verified on the Win11 VM). This made UNC-path option injection
   (now rejected on main by user@host/port validation) a SYSTEM-level risk, and it explains why ssh config is ignored for `net use` (#440).
   Fixed: launcher mounts run as the mapping user (`RunAs="."` with the `sshfs-win-svc.exe` console starter).
5. **Hangs on a dead connection** (#214 and others): no keepalives. Mitigated on main (15 s × 3 keepalive + `reconnect`
   for key classes); a 150 s outage on the Win11 VM recovers about 2 s after the network returns.
6. **Error 67** (#155, #459, #467): reproduced as a remount race after `net use /delete`; see #155's entry.
7. **RunAs first-launch hang** (found while fixing #440): as the user, `sshfs-win` inherited the launcher's SYSTEM
   console and Cygwin's `cons_master_thread` spun forever. Fixed on main by the `sshfs-win-svc.exe` starter (own
   hidden console). Its first version broke the password classes (stdin/stdout protocol); fix on `fix/password-class`.

## Test environments

- **CI** (`.github/workflows/build.yml`): a GitHub Windows runner with Windows' own OpenSSH server, plus a
  POSIX server (Cygwin sftp-server, connected via directport). Also runs the official v3.7.21011 release as a baseline.
- **Win11 VM** (Daniel's homelab): interactive tests with an admin account and a standard account,
  against a real Linux OpenSSH server (non-production TrueNAS VM).
