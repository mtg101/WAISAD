# Brings the game's windows to the front when you start it yourself (F5, or tools/play.bat with --front):
# Windows refuses a program that isn't already in front its own request, so this joins the input of the
# window that is in front for a moment and brings each window up, the last given the keys.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/to_front.ps1 <window handle> ...
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Handles)
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Front {
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int how);
    public static void Up(IntPtr h) {
        uint mine = GetCurrentThreadId();
        uint theirs = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero);
        AttachThreadInput(mine, theirs, true);
        ShowWindow(h, 5);
        BringWindowToTop(h);
        SetForegroundWindow(h);
        AttachThreadInput(mine, theirs, false);
    }
}
"@
foreach ($h in $Handles) { [Front]::Up([IntPtr][long]$h) }
