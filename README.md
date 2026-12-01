<h1 align="center">
    <img src="art/sshfs-glow.png" width="256"/>
    <br/>
    <br/>
    SSHFS-Win &middot; SSHFS for Windows
</h1>

> [!IMPORTANT]
> **This is an unofficial fork** of [SSHFS-Win](https://github.com/winfsp/sshfs-win), maintained by
> [@dmeiselman](https://github.com/dmeiselman). It is **not affiliated with or endorsed by** the SSHFS-Win
> maintainer or Navimatics LLC. It carries bug fixes and modernization (sshfs 3.7.7, current OpenSSH,
> host-key verification, keepalives, input validation, a fix for "access denied" on create) that are intended
> to be offered upstream as pull requests. Builds from this fork are unsigned and are labelled
> "unofficial build" in the installer. For official releases use the upstream project. Report problems with
> this fork's builds [here](https://github.com/dmeiselman/sshfs-win/issues), not upstream.


<p align="center">
    <b>Download</b><br>
    <a href="https://github.com/billziss-gh/sshfs-win/releases/latest">
        <img src="https://img.shields.io/github/release/billziss-gh/sshfs-win.svg?label=stable&style=for-the-badge"/>
    </a>
    <a href="https://github.com/billziss-gh/sshfs-win/releases">
        <img src="https://img.shields.io/github/release/billziss-gh/sshfs-win/all.svg?label=latest&colorB=e52e4b&style=for-the-badge"/>
    </a>
    <!-- a href="https://chocolatey.org/packages/sshfs">
        <img src="https://img.shields.io/badge/choco-install%20sshfs-black.svg?style=for-the-badge"/>
    </a -->
</p>

<p align="center">
    <b>GUI Frontends</b><br>
    <a href="https://github.com/mhogomchungu/sirikali/releases/latest">
        <img src="https://img.shields.io/github/release/mhogomchungu/sirikali.svg?label=SiriKali&style=for-the-badge"/>
    </a>
    <a href="https://github.com/evsar3/sshfs-win-manager/releases/latest">
        <img src="https://img.shields.io/github/release/evsar3/sshfs-win-manager.svg?label=SSHFS-Win-Manager&style=for-the-badge"/>
    </a>
    <a href="https://github.com/gregorkrebs/neosshwinmanager/releases/latest">
        <img src="https://img.shields.io/github/release/gregorkrebs/neosshwinmanager.svg?label=NEO%20SSH-Win%20Manager&style=for-the-badge"/>
    </a>
    <a href="https://github.com/huangzhenming/sshfs-win-tray/releases/latest">
        <img src="https://img.shields.io/github/release/huangzhenming/sshfs-win-tray.svg?label=sshfs-win-tray&style=for-the-badge"/>
    </a>
</p>

SSHFS-Win is a minimal port of [SSHFS](https://github.com/libfuse/sshfs) to Windows. Under the hood it uses [Cygwin](https://cygwin.com) for the POSIX environment and [WinFsp](https://github.com/billziss-gh/winfsp) for the FUSE functionality.

## Installation

- Install the latest version of [WinFsp](https://github.com/billziss-gh/winfsp/releases/latest).
- Install the latest version of [SSHFS-Win](https://github.com/billziss-gh/sshfs-win/releases). Choose the x64 or x86 installer according to your computer's architecture.

Both can also be easily installed with [WinGet](https://github.com/microsoft/winget-cli):

```console
winget install SSHFS-Win.SSHFS-Win
```

## Basic Usage

Once you have installed WinFsp and SSHFS-Win you can map a network drive to a directory on an SSHFS host using Windows Explorer or the `net use` command.


### Windows Explorer

In Windows Explorer select This PC > Map Network Drive and enter the desired drive letter and SSHFS path using the following UNC syntax:

    \\sshfs\REMUSER@HOST[\PATH]

The first time you map a particular SSHFS path you will be prompted for the SSHFS username and password. You may choose to save these credentials with the Windows Credential Manager in which case you will not be prompted again.

In order to unmap the drive, right-click on the drive icon in Windows Explorer and select Disconnect.

<p align="center">
<img src="cap.gif" height="450"/>
</p>

### Command Line

You can map a network drive from the command line using the `net use` command:

```
> net use X: \\sshfs\billziss@mac2018.local
The password is invalid for \\sshfs\billziss@mac2018.local.

Enter the user name for 'sshfs': billziss
Enter the password for sshfs:
The command completed successfully.
```

You can list your `net use` drives:

```
$ net use
New connections will be remembered.


Status       Local     Remote                    Network

-------------------------------------------------------------------------------
             X:        \\sshfs\billziss@mac2018.local
                                                WinFsp.Np
The command completed successfully.
```

Finally you can unmap the drive as follows:

```
$ net use X: /delete
X: was deleted successfully.
```

## UNC Syntax

The complete UNC syntax is as follows:

    \\sshfs\[LOCUSER=]REMUSER@HOST[!PORT][\PATH]
    \\sshfs.r\[LOCUSER=]REMUSER@HOST[!PORT][\PATH]
    \\sshfs.k\[LOCUSER=]REMUSER@HOST[!PORT][\PATH]
    \\sshfs.kr\[LOCUSER=]REMUSER@HOST[!PORT][\PATH]

- `REMUSER` is the remote user (i.e. the user on the SSHFS host whose credentials are being used for access).
- `HOST` is the SSHFS host.
- `PORT` is the remote port on the SSHFS host (optional; default is 22).
- `PATH` is the remote path. This is interpreted as follows:
    - The `sshfs` prefix maps to `HOST:~REMUSER/PATH` on the SSHFS host (i.e. relative to `REMUSER`'s home directory).
    - The `sshfs.r` prefix maps to `HOST:/PATH` on the SSHFS host (i.e. relative to the `HOST`'s root directory).
    - The `sshfs.k` prefix maps to `HOST:~REMUSER/PATH` and uses the ssh keys in `%USERPROFILE%/.ssh` (where `%USERPROFILE%` is the home directory of the local Windows user): the standard OpenSSH key files `id_rsa`, `id_ecdsa`, `id_ecdsa_sk`, `id_ed25519` and `id_ed25519_sk`, whichever exist. To specify a different specific key, define an alias of the HOST with the specific private ssh key you want to use in the ssh config. BEWARE: only keys without a pass phrase are supported.
    - The `sshfs.kr` prefix maps to `HOST:/PATH` and uses the ssh keys in `%USERPROFILE%/.ssh` (where `%USERPROFILE%` is the home directory of the local Windows user): the standard OpenSSH key files `id_rsa`, `id_ecdsa`, `id_ecdsa_sk`, `id_ed25519` and `id_ed25519_sk`, whichever exist. To specify a different specific key, define an alias of the HOST with the specific private ssh key you want to use in the ssh config. BEWARE: only keys without a pass phrase are supported.
- `LOCUSER` is the local Windows user (optional; `USERNAME` or `DOMAIN+USERNAME` format).
    - Please note that this functionality is rarely necessary with latest versions of WinFsp.

## GUI front ends

There are currently 4 GUI front ends for SSHFS-Win: [SiriKali](https://mhogomchungu.github.io/sirikali/), [SSHFS-Win-Manager](https://github.com/evsar3/sshfs-win-manager), [NEO SSH-Win Manager](https://github.com/gregorkrebs/neosshwinmanager) and [sshfs-win-tray](https://github.com/huangzhenming/sshfs-win-tray).

### SiriKali

[SiriKali](https://mhogomchungu.github.io/sirikali/) is a GUI front end for SSHFS-Win (and other file systems). Instructions on setting up SiriKali for SSHFS-Win can be found at this [link](https://github.com/mhogomchungu/sirikali/wiki/Frequently-Asked-Questions#90-how-do-i-add-options-to-connect-to-an-ssh-server). Please report problems with SiriKali in its [issues](https://github.com/mhogomchungu/sirikali/issues) page.

SiriKali supports:

- Password authentication.
- Public key authentication.
- Key Agents and KeePass 2.

### SSHFS-Win-Manager

[SSHFS-Win-Manager](https://github.com/evsar3/sshfs-win-manager) is a new GUI front end specifically for SSHFS-Win with a user-friendly and intuitive interface. SSHFS-Win-Manager integrates well with Windows and can be closed to the system tray. Please report problems with SSHFS-Win-Manager in its [issues](https://github.com/evsar3/sshfs-win-manager/issues) page.

SSHFS-Win-Manager supports:

- Password authentication.
- Public key authentication.

### NEO SSH-Win Manager

[NEO SSH-Win Manager](https://github.com/gregorkrebs/neosshwinmanager) is a modern GUI front end for SSHFS-Win, built with Python and PyQt6. It mounts remote SSH filesystems as Windows drive letters with one click, integrates with the Windows system tray, offers multi-user accounts with encrypted credential storage, per-user language, a live remote system info panel and a built-in SSH terminal. Please report problems with NEO SSH-Win Manager in its [issues](https://github.com/gregorkrebs/neosshwinmanager/issues) page.

NEO SSH-Win Manager supports:

- Password authentication.
- Public key authentication.
- SSH certificate authentication.

### sshfs-win-tray

[sshfs-win-tray](https://github.com/huangzhenming/sshfs-win-tray) is a small GUI and tray front end for SSHFS-Win, written in Rust. It is a single portable ~600 KB exe with no installer and no runtime dependencies. It keeps a list of connections, mounts them as drive letters via `sshfs-win.exe svc`, and can connect at startup and reconnect automatically; the tray icon shows the connection status. Please report problems with sshfs-win-tray in its [issues](https://github.com/huangzhenming/sshfs-win-tray/issues) page.

sshfs-win-tray supports:

- Password authentication (saved passwords are encrypted with Windows DPAPI).
- Public key authentication.

## Using Jump Hosts

sshfs-win itself does not currently support ssh tunneling, but something similar can be achieved using the built-in openSSH of windows.

- use openSSH t create a local port forward through the jump host to the target
  ```
  ssh -L <origin port of jump connection>:<target of tunnel>:<port of target to target> <adress of tunnel jump host>
  ```
  All standard settings of the ssh config may be used in this step.

  Reference example ssh config:
  ```
  create the file C:\Users\<UserName>\.ssh\config and/or add the following lines:

  Host <jump host alias>
    Hostname <adress of jump host>
    User <user name at jump host>
    IdentityFile <path to private key for login to the jump host, may have a pass phrase>
    IdentitesOnly yes
  ```
- connect to the target server using the following
  ```
  \\sshfs\REMUSER@localhost!<origin port of jump connection>
  ```
  or similar.


## Advanced Usage

It is possible to use the `sshfs-win.exe` and `sshfs.exe` programs directly for advanced usage scenarios. Both programs can be found in the `bin` subdirectory of the `SSHFS-Win` installation (usually `\Program Files\SSHFS-Win\bin`).

The `sshfs-win.exe` program is useful to launch `sshfs.exe` from a `cmd.exe` prompt (`sshfs-win cmd`) or to launch `sshfs.exe` under the control of the [WinFsp Launcher](https://github.com/billziss-gh/winfsp/wiki/WinFsp-Service-Architecture) (`sshfs-win svc`). The `sshfs-win.exe` program **SHOULD NOT** be used from Cygwin. The `sshfs-win.exe` program has the following usage:

```
usage: sshfs-win cmd SSHFS_COMMAND_LINE
    SSHFS_COMMAND_LINE  command line to pass to sshfs

usage: sshfs-win svc PREFIX X: [LOCUSER] [SSHFS_OPTIONS]
    PREFIX              Windows UNC prefix (note single backslash)
                        \sshfs[.SUFFIX]\[LOCUSER=]REMUSER@HOST[!PORT][\PATH]
                        sshfs: remote user home dir
                        sshfs.r: remote root dir
                        sshfs.k: remote user home dir with key authentication
                        sshfs.kr: remote root dir with key authentication
    LOCUSER             local user (DOMAIN+USERNAME)
    REMUSER             remote user
    HOST                remote host
    PORT                remote port
    PATH                remote path (relative to remote home or root)
    X:                  mount drive
    SSHFS_OPTIONS       additional options to pass to SSHFS
```

The `sshfs.exe` program can be used with an existing Cygwin installation, but it requires prior installation of FUSE for Cygwin on that Cygwin installation. FUSE for Cygwin is included with WinFsp and can be installed on a Cygwin installation by executing the command:

```
$ sh "$(cat /proc/registry32/HKEY_LOCAL_MACHINE/SOFTWARE/WinFsp/InstallDir | tr -d '\0')"/opt/cygfuse/install.sh
FUSE for Cygwin installed.
```

## Which account runs the mount

Drives mapped with Explorer's "Map Network Drive" or `net use` are started by the WinFsp launcher. SSHFS-Win configures the launcher with `RunAs="."`, so `sshfs.exe` and `ssh.exe` run as **the user who mapped the drive**, not as `NT AUTHORITY\SYSTEM` (as earlier versions did). As a result ssh uses that user's `%USERPROFILE%\.ssh` (keys, `config`, `known_hosts`), mounts end when that user logs off, and a problem in the connection setup cannot run code as SYSTEM.

## Passing options to sshfs for mapped network drives

When using mapped network drives created in Windows Explorer or using "net use", you can't directly pass options to sshfs. You can, however, pass them via a registry patch. When you then map a network drive or use "net use", the options are automatically passed in the background. Registry patches for common issues below are provided and serve as an example.

## Host key verification

SSHFS-Win verifies the identity of the server using SSH host keys. The first time you connect to a server its host key is recorded in `%USERPROFILE%\.ssh\known_hosts`; later connections are refused if the server presents a different key, which protects against man-in-the-middle attacks. (Earlier versions of SSHFS-Win did not verify host keys at all.)

If a server's key changes legitimately (e.g. it was reinstalled), remove its old entry:

```
ssh-keygen -R HOST -f "%USERPROFILE%\.ssh\known_hosts"
```

Behavior can be changed per class (`sshfs`, `sshfs.r`, `sshfs.k`, `sshfs.kr`) with the DWORD registry value `HostKeyChecking` under `HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\WinFsp\Services\CLASS`:

- `1` (default when absent): trust a server on first connection, refuse changed keys.
- `2`: refuse servers that are not already in `known_hosts`.
- `0`: do not verify host keys (previous behavior; not recommended).

## Keepalives and reconnecting

SSHFS-Win sends SSH keepalives by default (`ServerAliveInterval=15,ServerAliveCountMax=3`), so a dead connection (e.g. after sleep or a network change) is detected within about 45 seconds instead of hanging. To use different values pass your own, e.g. `-o ServerAliveInterval=30` as SSHFS_OPTIONS, or for "Map network drive"/"net use" apply the provided `ServerAliveInterval.reg` registry patch; your values then replace the defaults.

For key-based classes (`sshfs.k`, `sshfs.kr`) SSHFS-Win also passes `-o reconnect`, so the drive reconnects after the connection drops. It is not enabled for password-based classes, which cannot re-supply the password. To disable it set the DWORD registry value `Reconnect` to `0` under `HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\WinFsp\Services\CLASS`.

## Setting looser permissions for new files and directories

On a shared file server, the default permissions for new files created may be too strict and prevent others from reading and writing them. To set looser permissions, pass e.g. "-o create_file_umask=0117,create_dir_umask=0007" as SSHFS_OPTIONS. This will allow owner/group read and write permissions on new files and owner/group read, write and execute permissions on new directories.

Map network drive or "net use": Use the provided "GroupReadWrite.reg" registry patch.

## Project Organization

This is a simple project:

- `sshfs` is a submodule pointing to the original SSHFS project.
- `sshfs-win.c` is a simple wrapper around the sshfs program that is used to implement the "Map Network Drive" functionality.
- `sshfs-win.wxs` is a the Wix file that describes the SSHFS-Win installer.
- `patches` is a directory with a couple of simple patches over SSHFS.
- `Makefile` drives the overall process of building SSHFS-Win and packaging it into an MSI.

## Building

In order to build SSHFS-Win you will need Cygwin and the following Cygwin packages:

- gcc-core
- mingw64-x86_64-gcc-core (or mingw64-i686-gcc-core for x86 builds)
- git
- libglib2.0-devel
- make
- meson
- patch

You will also need:

- FUSE for Cygwin. It is included with WinFsp and can be installed on a Cygwin installation by executing the command:

    ```
    $ sh "$(cat /proc/registry32/HKEY_LOCAL_MACHINE/SOFTWARE/WinFsp/InstallDir | tr -d '\0')"/opt/cygfuse/install.sh
    FUSE for Cygwin installed.
    ```
- [Wix toolset](http://wixtoolset.org). This is a native Windows package that is used to build the SSHFS-Win MSI installer.

To build:

- Open a Cygwin prompt.
- Change directory to the sshfs-win repository.
- Issue `make`.
- The sshfs-win repository includes the upstream SSHFS project as a submodule; if you have not already done so, you must initialize it with `git submodule update --init sshfs`.

## License

SSHFS-Win uses the same license as SSHFS, which is GPLv2+. It interfaces with WinFsp which is GPLv3 with a FLOSS exception.

It also packages the following components:

- Cygwin: LGPLv3
- GLib2: LGPLv2
- SSH: "all components are under a BSD licence, or a licence more free than that"
