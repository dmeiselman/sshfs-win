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
 * code. Std handles are NOT passed: with non-console std handles Cygwin treats the
 * process as console-less (see above).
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

#include <windows.h>
#include <wchar.h>

static DWORD ChildProcessId;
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
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;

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
    si.cb = sizeof si;
    si.dwFlags = STARTF_USESHOWWINDOW;
    si.wShowWindow = SW_HIDE;

    SetConsoleCtrlHandler(CtrlHandler, TRUE);

    if (!CreateProcessW(exe, cmdline, 0, 0, FALSE,
        CREATE_NEW_CONSOLE | CREATE_NEW_PROCESS_GROUP | CREATE_SUSPENDED, 0, 0, &si, &pi))
        return 1;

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
