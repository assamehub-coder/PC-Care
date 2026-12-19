# PC Care

A Windows 10/11 source preview with three tabs. Run as a standard user. No installer, background service, downloads or PowerShell modules are required. The unsigned portable executable uses Windows PowerShell 5.1 already included in Windows 10/11.

## Try it

Double-click the portable `PC-Care.exe` if you have it. To run from source:

1. Download or clone this repository and extract it if needed.
2. Double-click `Start PC Care.cmd`, or open Windows PowerShell in the extracted folder and run:

```powershell
powershell.exe -NoProfile -STA -File .\src\Start-PC-Care.ps1
```

If Windows blocks downloaded scripts, review the source and follow your normal Windows policy for trusted scripts. Don't relax machine-wide policy.

- **Background apps:** Choose an app from the list, then click **Watch selected**. The preview looks for a previously observed last window to disappear. If the process remains and the window doesn't return in 15 seconds, it offers **Review and end**. This is explicitly confirmed and can discard unsaved work. **Minimizing does not authorize an action. There is no automatic termination.** Close-to-tray, multi-process apps and hold-open behavior are not generally supported. Window observation is not proof of user intent.
- **Startup:** Disable and restore shortcuts in your personal Startup folder. Disabled shortcuts are moved to `%LOCALAPPDATA%\PC-Care-Disabled-Startup`; nothing is overwritten. Registry entries, scheduled tasks, and system startup entries are not managed.
- **Cleaner:** Preview up to 200 top-level .tmp files older than seven days under your local Temp folder. Select files explicitly to recycle. Cancel if Windows offers permanent deletion instead of the Recycle Bin.

## Check before using important apps

Run the policy and syntax checks with `powershell.exe -NoProfile -File .\tests\Test-PC-Care.ps1`. The launcher's `-SmokeTest` compiles the Windows interop and enumerates windows without displaying the UI or modifying files. CI runs both on a Windows runner.

For a manual test, use a disposable desktop app: minimize it, restore it, close one of two windows, then close the last one. Verify that closing normally never offers force-end and reopening clears a candidate. Use a disposable shortcut and .tmp file to check disable/restore and recycling. Review the [design and full test checklist](DESIGN.md) before changing the process rules.

This preview is source only. No personal data, credentials or private AEHub code are part of this project.

## Build the portable executable

The Windows x64 launcher uses only the Go standard library. From the repository root, on Windows with Go installed, run:

```powershell
go build -trimpath -ldflags '-s -w -H=windowsgui' -o PC-Care.exe launcher.go
```

The launcher embeds the three source files and does not override Windows execution policy. It does not require administrator rights. It is not a signed installer.
