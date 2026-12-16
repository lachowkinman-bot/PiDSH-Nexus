# close-window-by-title.ps1 - send WM_CLOSE to windows whose title contains the given text.
# Usage: powershell -File scripts/close-window-by-title.ps1 -TitleContains "..." [-List]
#   -List only lists matching windows (does not close). Output is always a JSON array [{Handle,Title,Pid}].
# ASCII-only source on purpose: Windows PowerShell 5.1 without a BOM garbles non-ASCII script text.
param(
  [Parameter(Mandatory = $true)][string]$TitleContains,
  [switch]$List
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type @"
using System;
using System.Collections.Generic;
using System.Text;
using System.Runtime.InteropServices;
public static class UwWinClose {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] static extern IntPtr PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);

  public static string[] Run(string contains, bool listOnly) {
    var found = new List<string>();
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var sb = new StringBuilder(512);
      GetWindowText(h, sb, 512);
      var title = sb.ToString();
      if (!string.IsNullOrEmpty(title) && title.IndexOf(contains, StringComparison.OrdinalIgnoreCase) >= 0) {
        uint pid;
        GetWindowThreadProcessId(h, out pid);
        found.Add(h.ToInt64() + "|" + title + "|" + pid);
        if (!listOnly) PostMessage(h, 0x0010, IntPtr.Zero, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return found.ToArray();
  }
}
"@
$items = @()
foreach ($line in [UwWinClose]::Run($TitleContains, [bool]$List)) {
  $parts = $line -split '\|', 3
  $items += [pscustomobject]@{ Handle = [long]$parts[0]; Title = $parts[1]; Pid = [long]$parts[2] }
}
if ($items.Count -eq 0) { '[]'; exit 0 }
$json = $items | ConvertTo-Json -Depth 3 -Compress
if (-not $json.StartsWith('[')) { $json = "[$json]" }
$json
