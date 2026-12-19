Set-StrictMode -Version Latest

# Pure policy helpers; this file has no Windows side effects.
function Get-PcCloseState {
    param(
        [bool]$Alive, [bool]$WindowFound, [bool]$WindowExists,
        [bool]$WasMinimized, [bool]$HasCandidate, [bool]$DelayElapsed
    )
    if (-not $Alive) { return 'Exited' }
    if ($WindowFound) { return 'Watching' }
    if ($WindowExists -or $WasMinimized) { return 'Ignored' }
    if (-not $HasCandidate) { return 'Candidate' }
    if (-not $DelayElapsed) { return 'Waiting' }
    return 'Review'
}

function Test-PcTempItem {
    param([System.IO.FileSystemInfo]$Item, [string]$Root, [datetime]$CutoffUtc)
    if ($null -eq $Item -or $Item -isnot [System.IO.FileInfo]) { return $false }
    if (-not [string]::Equals($Item.DirectoryName, $Root, [StringComparison]::OrdinalIgnoreCase)) {
        return $false
    }
    $excluded = [IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::System -bor
        [IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::ReadOnly
    return ($Item.Exists -and $Item.Extension -ieq '.tmp' -and
        $Item.LastWriteTimeUtc -lt $CutoffUtc -and ($Item.Attributes -band $excluded) -eq 0)
}

function Test-PcTarget {
    param([string]$Path, [string]$WindowsRoot, [int]$Session, [int]$OwnSession,
          [int]$ProcessId, [int]$OwnProcessId)
    if (-not $Path -or $ProcessId -le 4 -or $ProcessId -eq $OwnProcessId -or
        $Session -le 0 -or $Session -ne $OwnSession) { return $false }
    if ($Path -notmatch '^[A-Za-z]:\\' -or [IO.Path]::GetExtension($Path) -ine '.exe') { return $false }
    $leaf = ($Path -split '\\')[-1]
    $name = [IO.Path]::GetFileNameWithoutExtension($leaf)
    if ($name -match '^(explorer|applicationframehost|svchost|msedgewebview2|msedge|chrome|firefox|brave|opera|iexplore|winword|excel|powerpnt|outlook|onedrive|dropbox|teams|ms-teams|steam|discord|pwsh|powershell|cmd|windowsterminal|obs64|processhacker|systeminformer|procexp|procexp64|taskmgr)$') { return $false }
    $windowsPrefix = $WindowsRoot.TrimEnd('\') + '\'
    return -not $Path.StartsWith($windowsPrefix, [StringComparison]::OrdinalIgnoreCase)
}
