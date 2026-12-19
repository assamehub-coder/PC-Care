# PC Care

Original design targets for PC Care. The current source preview implements a safer subset documented in the README; automatic termination and several safeguards below are not yet implemented.

## Current review: Background apps

**Goal:** If the user closes the last window of an explicitly selected app, give it 15 seconds to exit by itself. End its remaining process only if the app/version is supported and the close is reliable. Minimizing must never trigger the rule.

### Product behavior

- Off by default, with a separate opt-in per supported app. A preview mode can say “Would start a countdown” without ending anything. One practice close does not automatically enable the rule.
- Start only after a supported last-window close. Ignore minimize, minimize to tray, Alt+Tab, Win+D, virtual desktop changes, idle time, lock, and apps that have never had a qualifying window.
- Show a visible countdown with Cancel, even when PC Care is in the tray. If the notice cannot be shown, skip. Cancel if the window returns, the user changes the rule, monitoring pauses or quits, the session locks, or the machine suspends.
- If the original process exits without intervention, log “Closed normally.” Otherwise recheck identity, windows, and protection before ending only the originally tracked process. Wait for confirmed exit before saying “Ended (forced).” The countdown is a grace period, not a graceful shutdown.
- Do not end system processes, services, security tools, shared hosts, elevated apps, browsers, Office, or sync, VPN, download, recording and gaming apps in v1. Do not elevate or kill whole process trees. Known active background work is a reason to skip; low activity is not proof it is safe.
- If a true close cannot be separated from hiding or rebuilding a window, leave the app unsupported. Support close-to-tray only where that specific app/version has been tested. An update returns it to preview.

### Engineering questions for review

- Can supported apps provide a reliable close signal without injection or recording input? Window destruction, hiding, and minimizing are observations, not proof of intent. Consider an out-of-context WinEvent hook and targeted window rechecks, rather than continuous scanning.
- Define qualifying windows carefully: multiple main windows, dialogs, splash windows, minimized or cloaked windows, and windows restored by single-instance apps.
- Bind the decision to the original process handle, executable path, creation time, and user session. Prevent a replacement process or unrelated child from being ended. Account for missed events and asynchronous termination.
- Propose the smallest testable set: a controlled desktop test app that normally exits and one separately verified tray app. Use preview for unsupported cases.

### Acceptance checklist

| Scenario | Expected result |
| --- | --- |
| Minimize, minimize to tray, Win+D, Alt+Tab, change virtual desktop | No countdown |
| Close one of two main windows | No countdown |
| Close last qualifying window for an opted-in, supported app | Notice and 15-second countdown |
| Process exits itself, or window returns during countdown | No forced ending |
| Close-vs-hide signal is ambiguous, app updated, or target is protected | No forced ending |
| Pause, quit, disable rule, lock, suspend, or cancel | Discard pending countdown |
| App has known active background work, or notice cannot be shown | Skip |
| Original process exits and is replaced | Replacement remains untouched |

## Later tabs

- **Startup:** Review sign-in apps, disable selected entries, and undo reversible changes. Leave system and security entries alone.
- **Cleaner:** Preview old temporary files and space savings before deletion. No registry cleaning, Downloads, documents, or browser data.

## Review workflow

Use an issue for design questions and a branch or pull request for proposed changes. Review the Background apps behavior and test plan before implementation. Keep secrets and personal machine data out of the repository.

References: [Windows event constants](https://learn.microsoft.com/en-us/windows/win32/winauto/event-constants), [SetWinEventHook](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwineventhook), and [TerminateProcess](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-terminateprocess).
