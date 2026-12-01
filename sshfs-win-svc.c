/**
 * sshfs-win-svc.c
 *
 * Native (non-Cygwin) starter that the WinFsp launcher runs instead of sshfs-win.exe.
 *
 * The WinFsp launcher allocates a hidden console for itself and its file system
 * processes inherit it; it stops a file system with Ctrl+Break into that console
 * (and TerminateProcess after a timeout). Under RunAs="." the file system runs as
 * the mounting user, but the inherited console belongs to SYSTEM: Cygwin's console
 * thread (fhandler_console::cons_master_thread) then spins forever before
 * sshfs-win's main(), so the mount never starts. A process without a console is no
 * better: Cygwin creates its own hidden console and sshfs's socketpair to ssh breaks.
 *
 * This starter (a native console program, so it shares the launcher's console and
 * receives its Ctrl+Break) runs sshfs-win.exe from the same directory in a NEW,
 * hidden console that belongs to the mounting user, in a new process group. On
 * Ctrl+Break/Ctrl+C/close it forwards Ctrl+Break into that console, so sshfs unmounts
 * gracefully, and waits for it. It passes through the command line and the exit
 * code.
 *
 * Std handles: when the launcher gives us pipes (it does for Credentials=1 classes,
 * where it writes the password to stdin and waits for sshfs's "OK"/"KO" on stdout,
 * see patches/00-passwd.patch), they are passed through unchanged as the child's
 * std handles, exactly as the launcher would have given them to sshfs-win; the child
 * still has its own console attached, which is what Cygwin needs. We then close our
 * copies, so the launcher sees end-of-file when sshfs closes stdout. Otherwise
 * (no pipes) the child uses its new console's handles.
 *
 * The child tree is placed in a kill-on-close job, so if the launcher has to
 * TerminateProcess this starter, sshfs-win, sshfs and ssh end too instead of being
 * orphaned.
 */
/*
 * This file is part of SSHFS-Win.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 */

#define _WIN32_WINNT 0x0601     /* PROC_THREAD_ATTRIBUTE_HANDLE_LIST */
#include <windows.h>
#include <wchar.h>

static DWORD ChildProcessId;

static BOOL IsPipe(HANDLE h)
{
    return 0 != h && INVALID_HANDLE_VALUE != h && FILE_TYPE_PIPE == GetFileType(h);
}
static volatile LONG Forwarded;

static BOOL WINAPI CtrlHandler(DWORD CtrlType)
{
    switch (CtrlType)
    {
    case CTRL_C_EVENT:
    case CTRL_BREAK_EVENT:
    case CTRL_CLOSE_EVENT:
    case CTRL_LOGOFF_EVENT:
    case CTRL_SHUTDOWN_EVENT:
        if (0 != ChildProcessId && 0 == InterlockedExchange(&Forwarded, 1))
        {
            /*
             * Move to the child's console and signal its process group. The child was
             * created with CREATE_NEW_PROCESS_GROUP, so its group id is its process id.
             * Ignore the event ourselves while attached to that console.
             */
            FreeConsole();
            if (AttachConsole(ChildProcessId))
            {
                SetConsoleCtrlHandler(0, TRUE);
                GenerateConsoleCtrlEvent(CTRL_BREAK_EVENT, ChildProcessId);
            }
        }
        return TRUE;    /* keep running: the main thread waits for the child to exit */
    default:
        return FALSE;
    }
}

int wmain(int argc, wchar_t **argv)
{
    static const WCHAR target[] = L"sshfs-win.exe";
    WCHAR exe[MAX_PATH], *slash, *args, *cmdline;
    size_t size;
    DWORD n, code = 1;
    HANDLE job;
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits;
    STARTUPINFOEXW si;
    PROCESS_INFORMATION pi;
    HANDLE stdio[3], inherit[3];
    DWORD ninherit = 0, flags;
    SIZE_T attrsize = 0;
    BOOL passstdio;

    (void)argc; (void)argv;

    /* sshfs-win.exe lives next to this executable */
    n = GetModuleFileNameW(0, exe, MAX_PATH);
    if (0 == n || MAX_PATH == n)
        return 1;
    slash = wcsrchr(exe, L'\\');
    if (0 == slash || (size_t)(slash + 1 - exe) + ARRAYSIZE(target) > MAX_PATH)
        return 1;
    wcscpy(slash + 1, target);

    /* our own command line minus the program name (quoted or not) */
    args = GetCommandLineW();
    if (L'"' == *args)
    {
        for (args++; *args && L'"' != *args; args++)
            ;
        if (*args)
            args++;
    }
    else
        for (; *args && L' ' != *args && L'\t' != *args; args++)
            ;
    while (L' ' == *args || L'\t' == *args)
        args++;

    /* "<exe>" <original arguments> */
    size = wcslen(exe) + wcslen(args) + 4;
    cmdline = HeapAlloc(GetProcessHeap(), 0, size * sizeof(WCHAR));
    if (0 == cmdline)
        return 1;
    _snwprintf(cmdline, size, L"\"%ls\" %ls", exe, args);
    cmdline[size - 1] = L'\0';

    job = CreateJobObjectW(0, 0);
    if (0 != job)
    {
        memset(&limits, 0, sizeof limits);
        limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        if (!SetInformationJobObject(job, JobObjectExtendedLimitInformation, &limits, sizeof limits))
        {
            CloseHandle(job);
            job = 0;
        }
    }

    /* a new console (owned by the user we run as) whose window is hidden */
    memset(&si, 0, sizeof si);
    si.StartupInfo.cb = sizeof si;
    si.StartupInfo.dwFlags = STARTF_USESHOWWINDOW;
    si.StartupInfo.wShowWindow = SW_HIDE;
    flags = CREATE_NEW_CONSOLE | CREATE_NEW_PROCESS_GROUP | CREATE_SUSPENDED;

    /* the launcher's stdin/stdout pipes carry the password protocol: pass them on */
    stdio[0] = GetStdHandle(STD_INPUT_HANDLE);
    stdio[1] = GetStdHandle(STD_OUTPUT_HANDLE);
    stdio[2] = GetStdHandle(STD_ERROR_HANDLE);
    /* never hand on a handle to the launcher's (SYSTEM's) console: that is what hangs Cygwin */
    if (0 != stdio[2] && INVALID_HANDLE_VALUE != stdio[2] &&
        FILE_TYPE_PIPE != GetFileType(stdio[2]) && FILE_TYPE_DISK != GetFileType(stdio[2]))
        stdio[2] = 0;
    passstdio = IsPipe(stdio[0]) && IsPipe(stdio[1]);
    if (passstdio)
    {
        for (DWORD i = 0; i < 3; i++)
            if (0 != stdio[i] && INVALID_HANDLE_VALUE != stdio[i] &&
                (0 == i || stdio[i] != stdio[i - 1]) &&
                SetHandleInformation(stdio[i], HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT))
                inherit[ninherit++] = stdio[i];
        si.StartupInfo.dwFlags |= STARTF_USESTDHANDLES;
        si.StartupInfo.hStdInput = stdio[0];
        si.StartupInfo.hStdOutput = stdio[1];
        si.StartupInfo.hStdError = stdio[2];
        /* inherit exactly these handles and nothing else */
        InitializeProcThreadAttributeList(0, 1, 0, &attrsize);
        si.lpAttributeList = HeapAlloc(GetProcessHeap(), 0, attrsize);
        if (0 == si.lpAttributeList ||
            !InitializeProcThreadAttributeList(si.lpAttributeList, 1, 0, &attrsize) ||
            !UpdateProcThreadAttribute(si.lpAttributeList, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
                inherit, ninherit * sizeof(HANDLE), 0, 0))
            return 1;
        flags |= EXTENDED_STARTUPINFO_PRESENT;
    }

    SetConsoleCtrlHandler(CtrlHandler, TRUE);

    if (!CreateProcessW(exe, cmdline, 0, 0, passstdio, flags, 0, 0, &si.StartupInfo, &pi))
        return 1;

    if (passstdio)
    {
        /*
         * Drop our copies: the launcher must see end-of-file on stdout when sshfs has
         * answered and closed it, which it would not while we still hold a write end.
         */
        DeleteProcThreadAttributeList(si.lpAttributeList);
        HeapFree(GetProcessHeap(), 0, si.lpAttributeList);
        SetStdHandle(STD_INPUT_HANDLE, 0);
        SetStdHandle(STD_OUTPUT_HANDLE, 0);
        SetStdHandle(STD_ERROR_HANDLE, 0);
        for (DWORD i = 0; i < ninherit; i++)
            CloseHandle(inherit[i]);
    }

    if (0 != job)
        AssignProcessToJobObject(job, pi.hProcess);     /* best effort */
    ChildProcessId = pi.dwProcessId;
    ResumeThread(pi.hThread);
    CloseHandle(pi.hThread);

    WaitForSingleObject(pi.hProcess, INFINITE);
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hProcess);

    /* closing the job kills anything left in it (e.g. an exec'd sshfs/ssh) */
    if (0 != job)
        CloseHandle(job);
    HeapFree(GetProcessHeap(), 0, cmdline);

    return (int)code;
}
