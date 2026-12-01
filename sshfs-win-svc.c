/**
 * sshfs-win-svc.c
 *
 * Native (non-Cygwin) starter that the WinFsp launcher runs instead of sshfs-win.exe.
 *
 * The launcher is a service without a console and starts the file system process
 * without DETACHED_PROCESS or CREATE_NO_WINDOW, so a console program gets a brand new
 * console. Under RunAs="." (the file system runs as the mounting user, in session 0)
 * the first such console is broken and Cygwin's console thread
 * (fhandler_console::cons_master_thread) spins forever before sshfs-win's main().
 * Making sshfs-win itself a GUI program avoids the console but breaks sshfs's
 * socketpair to ssh (Cygwin then creates its own hidden console).
 *
 * This starter is a GUI-subsystem native program (so no console is created for it)
 * that runs sshfs-win.exe from the same directory with CREATE_NO_WINDOW: Windows
 * gives it a normal, hidden console and the sshfs/ssh process tree is the same as
 * when run from a terminal. It passes through the command line, the standard handles
 * (e.g. the launcher's Stderr file) and the exit code.
 *
 * The launcher stops a file system with Ctrl+Break and, if that fails (it does for a
 * process without a console), TerminateProcess. The child tree is therefore placed in
 * a job that is killed when this starter's handle to it closes, so terminating the
 * starter also ends sshfs-win, sshfs and ssh instead of orphaning them.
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

int WINAPI wWinMain(HINSTANCE Instance, HINSTANCE PrevInstance, PWSTR CmdArgs, int ShowCmd)
{
    static const WCHAR target[] = L"sshfs-win.exe";
    WCHAR exe[MAX_PATH], *slash, *cmdline;
    size_t size;
    DWORD n, flags, code = 1;
    HANDLE job;
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits;
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;

    (void)Instance; (void)PrevInstance; (void)ShowCmd;

    /* sshfs-win.exe lives next to this executable */
    n = GetModuleFileNameW(0, exe, MAX_PATH);
    if (0 == n || MAX_PATH == n)
        return 1;
    slash = wcsrchr(exe, L'\\');
    if (0 == slash || (size_t)(slash + 1 - exe) + ARRAYSIZE(target) > MAX_PATH)
        return 1;
    wcscpy(slash + 1, target);

    /* "<exe>" <original arguments> */
    size = wcslen(exe) + wcslen(CmdArgs) + 4;
    cmdline = HeapAlloc(GetProcessHeap(), 0, size * sizeof(WCHAR));
    if (0 == cmdline)
        return 1;
    _snwprintf(cmdline, size, L"\"%ls\" %ls", exe, CmdArgs);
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

    /*
     * Do NOT pass std handles (STARTF_USESTDHANDLES): sshfs-win must see the
     * console's own handles. With non-console std handles (e.g. the launcher's
     * Stderr file) Cygwin treats the process as console-less, creates its own
     * hidden console (conhost -ForceV1) and sshfs's socketpair to ssh breaks.
     */
    memset(&si, 0, sizeof si);
    si.cb = sizeof si;
#if defined(SSHFS_WIN_SVC_HIDDEN_CONSOLE)
    /* a new console whose window is hidden */
    si.dwFlags = STARTF_USESHOWWINDOW;
    si.wShowWindow = SW_HIDE;
    flags = CREATE_NEW_CONSOLE;
#else
    /* a console without a window at all */
    flags = CREATE_NO_WINDOW;
#endif

    if (!CreateProcessW(exe, cmdline, 0, 0, FALSE,
        flags | CREATE_SUSPENDED, 0, 0, &si, &pi))
        return 1;

    if (0 != job)
        AssignProcessToJobObject(job, pi.hProcess);     /* best effort */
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
