#requires -Version 5.1
param([switch]$SmokeTest)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Policy.ps1')
Add-Type -AssemblyName System.Windows.Forms,System.Drawing,Microsoft.VisualBasic
Add-Type -Path (Join-Path $PSScriptRoot 'Windows.cs')
if ($SmokeTest) {
    [void][PcCare.Windows]::AppWindows()
    'Windows assemblies loaded and window enumeration succeeded.'
    return
}
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    throw 'Start with powershell.exe -NoProfile -STA -File .\src\Start-PC-Care.ps1'
}
[Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object Windows.Forms.Form
$form.Text = 'PC Care'
$form.ClientSize = [Drawing.Size]::new(730,420)
$form.MinimumSize = [Drawing.Size]::new(746,459)
$form.StartPosition = 'CenterScreen'
$form.Font = [Drawing.Font]::new('Segoe UI',10)
$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$form.Controls.Add($tabs)

function New-Page([string]$Title,[string]$Intro) {
    $page = New-Object Windows.Forms.TabPage
    $page.Text = $Title
    $page.Padding = [Windows.Forms.Padding]::new(12)
    $tabs.TabPages.Add($page)
    $body = New-Object Windows.Forms.TableLayoutPanel
    $body.Dock = 'Fill'
    $body.ColumnCount = 1
    $body.RowCount = 4
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',50))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',42))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',34))
    $page.Controls.Add($body)
    $label = New-Object Windows.Forms.Label
    $label.Text = $Intro
    $label.Dock = 'Fill'
    $body.Controls.Add($label,0,0)
    $list = New-Object Windows.Forms.ListBox
    $list.Dock = 'Fill'
    $list.IntegralHeight = $false
    $list.HorizontalScrollbar = $true
    $body.Controls.Add($list,0,1)
    $buttons = New-Object Windows.Forms.FlowLayoutPanel
    $buttons.Dock = 'Fill'
    $body.Controls.Add($buttons,0,2)
    $status = New-Object Windows.Forms.Label
    $status.Dock = 'Fill'
    $status.AccessibleName = "$Title status"
    $body.Controls.Add($status,0,3)
    return @{ List=$list; Buttons=$buttons; Status=$status }
}
function Add-Button($Page,[string]$Text,[scriptblock]$Click) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text
    $b.AutoSize = $true
    $b.MinimumSize = [Drawing.Size]::new(95,30)
    $b.Add_Click($Click)
    $Page.Buttons.Controls.Add($b)
    return $b
}
function Confirm-Pc([string]$Message) {
    return [Windows.Forms.MessageBox]::Show($form,$Message,'PC Care',
        [Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,
        [Windows.Forms.MessageBoxDefaultButton]::Button2) -eq [Windows.Forms.DialogResult]::Yes
}
function Show-Problem($Page,$Failure) { $Page.Status.Text = 'No change: ' + $Failure.Exception.Message }

$watch = New-Page 'Background apps' 'Watch one app. PC Care ignores minimized or hidden windows and never ends an app automatically in this preview.'
$script:running = @()
$script:target = $null
$script:ownSession = [Diagnostics.Process]::GetCurrentProcess().SessionId
$script:clock = [Diagnostics.Stopwatch]::StartNew()
$script:lastTick = 0L
function Get-EligibleProcess([int]$IdToRead) {
    $p = Get-Process -Id $IdToRead -ErrorAction Stop
    try {
        $path = $p.Path
        if (-not (Test-PcTarget $path $env:windir $p.SessionId $script:ownSession $p.Id $PID)) { return }
        return [pscustomobject]@{ Id=$p.Id; Path=$path; Started=$p.StartTime.ToFileTimeUtc() }
    } finally { $p.Dispose() }
}
function Refresh-Apps {
    $watch.List.Items.Clear()
    $script:running = @(
        [PcCare.Windows]::AppWindows() | Group-Object ProcessId | ForEach-Object {
            try { Get-EligibleProcess ([int]$_.Name) } catch { }
        } | Sort-Object Path,Id
    )
    foreach ($p in $script:running) {
        [void]$watch.List.Items.Add(('{0}  [PID {1}]' -f $p.Path,$p.Id))
    }
}
[void](Add-Button $watch 'Refresh list' {
    try { Refresh-Apps } catch { Show-Problem $watch $_ }
})
[void](Add-Button $watch 'Watch selected' {
    try {
        $i = $watch.List.SelectedIndex
        if ($i -lt 0) { return }
        $chosen = $script:running[$i]
        $now = Get-EligibleProcess $chosen.Id
        if ($null -eq $now -or $now.Started -ne $chosen.Started -or $now.Path -ine $chosen.Path) {
            throw 'That app changed. Refresh and select it again.'
        }
        $script:target = @{ Id=$now.Id; Path=$now.Path; Started=$now.Started; Handle=[IntPtr]::Zero; Minimized=$true; Since=-1L; State='Watching' }
        $script:lastTick = $script:clock.ElapsedMilliseconds
        $endButton.Enabled = $false
        $watch.Status.Text = 'Watching ' + [IO.Path]::GetFileName($now.Path)
    } catch { Show-Problem $watch $_ }
})
[void](Add-Button $watch 'Stop watching' {
    $script:target = $null
    $endButton.Enabled = $false
    $watch.Status.Text = 'Watch stopped.'
})
$endButton = Add-Button $watch 'Review and end...' {
    $t = $script:target
    if ($null -eq $t -or $t.State -ne 'Review') { return }
    $question = "Force end this app? Unsaved work or background transfers may be lost." + [Environment]::NewLine + [Environment]::NewLine + $t.Path
    if (-not (Confirm-Pc $question)) { return }
    try {
        if (-not [object]::ReferenceEquals($script:target,$t) -or $t.State -ne 'Review') {
            throw 'The close candidate changed.'
        }
        $p = Get-EligibleProcess $t.Id
        if ($null -eq $p -or $p.Path -ine $t.Path -or $p.Started -ne $t.Started) {
            throw 'The app identity changed.'
        }
        if (-not [PcCare.Windows]::EndAfterReview($t.Id,$t.Started,$t.Handle)) {
            throw 'The app reopened, exited, or Windows refused access.'
        }
        $script:target = $null
        $endButton.Enabled = $false
        $watch.Status.Text = 'Force-end requested. Refresh the list to check.'
    } catch {
        $script:target = $null
        $endButton.Enabled = $false
        Show-Problem $watch $_
    }
}
$endButton.Enabled = $false
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 650
$timer.Add_Tick({
    $nowMs = $script:clock.ElapsedMilliseconds
    $gap = $nowMs - $script:lastTick
    $script:lastTick = $nowMs
    $t = $script:target
    if ($null -eq $t) { return }
    try {
        if ($gap -gt 3000) {
            $t.Handle = [IntPtr]::Zero
            $t.Since = -1L
            $t.State = 'Watching'
            $endButton.Enabled = $false
        }
        $p = Get-Process -Id $t.Id -ErrorAction SilentlyContinue
        $alive = $null -ne $p
        if ($alive) {
            try { $alive = $p.StartTime.ToFileTimeUtc() -eq $t.Started }
            finally { $p.Dispose() }
        }
        if (-not $alive) {
            $script:target = $null
            $endButton.Enabled = $false
            $watch.Status.Text = 'The selected process exited on its own.'
            return
        }
        $windows = @([PcCare.Windows]::AppWindows() | Where-Object ProcessId -eq $t.Id)
        if ($windows.Count -gt 0) {
            $t.Since = -1L
            $t.Handle = [IntPtr]::Zero
            $t.Minimized = $true
            if ($windows.Count -eq 1) {
                $t.Handle = $windows[0].Handle
                $t.Minimized = $windows[0].Minimized
            }
        }
        $tracked = $t.Handle -ne [IntPtr]::Zero
        $exists = $tracked -and [PcCare.Windows]::StillOwns($t.Handle,$t.Id)
        $ignored = -not $tracked -or $t.Minimized
        $elapsed = $t.Since -ge 0 -and ($nowMs - $t.Since) -ge 15000
        $t.State = Get-PcCloseState $alive ($windows.Count -gt 0) $exists $ignored ($t.Since -ge 0) $elapsed
        if ($t.State -eq 'Candidate') { $t.Since = $nowMs }
        if ($t.State -eq 'Ignored') { $t.Since = -1L }
        $endButton.Enabled = $t.State -eq 'Review'
        $watch.Status.Text = switch ($t.State) {
            'Watching' { 'Watching ' + [IO.Path]::GetFileName($t.Path) }
            'Ignored' { 'No eligible close observed. No action taken.' }
            'Review' { 'Window gone; process still running. You can review and end it.' }
            default { 'Possible close. Waiting up to 15 seconds for a normal exit or reopen.' }
        }
    } catch {
        $script:target = $null
        $endButton.Enabled = $false
        Show-Problem $watch $_
    }
})
$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })

$startup = New-Page 'Startup' 'Disable or restore shortcuts in your personal Startup folder. Registry entries, services and shared shortcuts are unchanged.'
$startupRoot = [Environment]::GetFolderPath([Environment+SpecialFolder]::Startup)
$local = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
$disabledRoot = Join-Path $local 'PC-Care-Disabled-Startup'
$script:shortcuts = @()
function Assert-PlainFolder([string]$Folder) {
    if (-not $Folder) { throw 'The folder is unavailable.' }
    $d = Get-Item -LiteralPath $Folder -Force
    if (-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Linked folders are unsupported.'
    }
}
function Refresh-Startup {
    Assert-PlainFolder $startupRoot
    $startup.List.Items.Clear()
    $script:shortcuts = @(
        foreach ($folder in @($startupRoot,$disabledRoot)) {
            if (-not (Test-Path -LiteralPath $folder)) { continue }
            Assert-PlainFolder $folder
            foreach ($file in (Get-ChildItem -LiteralPath $folder -Filter '*.lnk' -File)) {
                if ($file.Extension -ine '.lnk' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
                [pscustomobject]@{ File=$file; Disabled=($folder -eq $disabledRoot) }
            }
        }
    )
    foreach ($entry in $script:shortcuts) {
        $label = if ($entry.Disabled) { 'Disabled' } else { 'Enabled' }
        [void]$startup.List.Items.Add(('{0}  |  {1}' -f $label,$entry.File.Name))
    }
    $startup.Status.Text = "$($script:shortcuts.Count) shortcuts."
}
[void](Add-Button $startup 'Refresh list' {
    try { Refresh-Startup } catch { Show-Problem $startup $_ }
})
[void](Add-Button $startup 'Disable / restore...' {
    try {
        $i = $startup.List.SelectedIndex
        if ($i -lt 0) { return }
        $entry = $script:shortcuts[$i]
        $source = $entry.File.FullName
        $dest = if ($entry.Disabled) { $startupRoot } else { $disabledRoot }
        $verb = if ($entry.Disabled) { 'Restore' } else { 'Disable' }
        if (-not (Confirm-Pc "$verb startup shortcut '$($entry.File.Name)'?")) { return }
        if (-not (Test-Path -LiteralPath $dest)) {
            if ($entry.Disabled) { throw 'The original Startup folder is unavailable.' }
            [void][IO.Directory]::CreateDirectory($dest)
        }
        Assert-PlainFolder $entry.File.DirectoryName
        Assert-PlainFolder $dest
        $file = Get-Item -LiteralPath $source -Force
        if ($file -isnot [IO.FileInfo] -or $file.Extension -ine '.lnk' -or
            ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Shortcut changed.' }
        [IO.File]::Move($file.FullName,(Join-Path $dest $file.Name))
        Refresh-Startup
        $startup.Status.Text = 'Shortcut updated. Running apps are unchanged.'
    } catch { Show-Problem $startup $_ }
})

$clean = New-Page 'Cleaner' 'Preview old .tmp files, then select which ones to recycle. Cancel if Windows offers permanent deletion instead.'
$clean.List.SelectionMode = 'MultiExtended'
$tempRoot = Join-Path $local 'Temp'
$script:tempItems = @()
function Scan-Temp {
    Assert-PlainFolder $tempRoot
    $clean.List.Items.Clear()
    $cutoff = [datetime]::UtcNow.AddDays(-7)
    $script:tempItems = @(Get-ChildItem -LiteralPath $tempRoot -Filter '*.tmp' -File |
        Where-Object { Test-PcTempItem $_ $tempRoot $cutoff } |
        Sort-Object LastWriteTimeUtc | Select-Object -First 200)
    foreach ($f in $script:tempItems) {
        [void]$clean.List.Items.Add(('{0}  |  {1:N0} KB' -f $f.Name,($f.Length / 1KB)))
    }
    $clean.Status.Text = "$($script:tempItems.Count) files shown (up to 200 per scan)."
}
[void](Add-Button $clean 'Scan' {
    try { Scan-Temp } catch { Show-Problem $clean $_ }
})
[void](Add-Button $clean 'Recycle selected...' {
    try {
        $selected = @($clean.List.SelectedIndices | ForEach-Object { $script:tempItems[[int]$_] })
        if ($selected.Count -eq 0 -or -not (Confirm-Pc "Move $($selected.Count) selected files to the Recycle Bin?")) { return }
        $moved = 0
        $cutoff = [datetime]::UtcNow.AddDays(-7)
        foreach ($file in $selected) {
            try {
                Assert-PlainFolder $tempRoot
                $fresh = Get-Item -LiteralPath $file.FullName -Force
                if (-not (Test-PcTempItem $fresh $tempRoot $cutoff)) { continue }
                if ($fresh.Length -ne $file.Length -or $fresh.LastWriteTimeUtc -ne $file.LastWriteTimeUtc) { continue }
                [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($fresh.FullName,
                    [Microsoft.VisualBasic.FileIO.UIOption]::AllDialogs,
                    [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin,
                    [Microsoft.VisualBasic.FileIO.UICancelOption]::ThrowException)
                $moved++
            } catch { }
        }
        Scan-Temp
        $clean.Status.Text = "$moved moved; $($selected.Count - $moved) skipped."
    } catch { Show-Problem $clean $_ }
})
$form.Add_Shown({
    try { Refresh-Apps } catch { Show-Problem $watch $_ }
    try { Refresh-Startup } catch { Show-Problem $startup $_ }
    $clean.Status.Text = 'Choose Scan to preview files.'
    $timer.Start()
})
[void]$form.ShowDialog()
$form.Dispose()
