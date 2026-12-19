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
$form.ClientSize = [Drawing.Size]::new(950,550)
$form.MinimumSize = [Drawing.Size]::new(730,480)
$form.StartPosition = 'CenterScreen'
$form.Font = [Drawing.Font]::new('Segoe UI',10)
$navy = [Drawing.Color]::FromArgb(17,25,39)
$panelColor = [Drawing.Color]::FromArgb(27,39,57)
$blue = [Drawing.Color]::FromArgb(37,99,235)
$info = [Drawing.Color]::FromArgb(29,53,94)
$foreground = [Drawing.Color]::FromArgb(242,247,255)
$muted = [Drawing.Color]::FromArgb(182,199,220)
$green = [Drawing.Color]::FromArgb(110,227,150)
$amber = [Drawing.Color]::FromArgb(255,201,98)
$form.BackColor = $navy
$form.ForeColor = $foreground
$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$tabs.DrawMode = 'OwnerDrawFixed'
$tabs.SizeMode = 'Fixed'
$tabs.ItemSize = [Drawing.Size]::new(150,36)
$tabs.Padding = [Drawing.Point]::new(12,4)
$tabs.Add_DrawItem({
    param($sender,$draw)
    $active = $draw.Index -eq $sender.SelectedIndex
    $color = if ($active) { $blue } else { $panelColor }
    $ink = if ($active) { [Drawing.Color]::White } else { $muted }
    $brush = [Drawing.SolidBrush]::new($color)
    try { $draw.Graphics.FillRectangle($brush,$draw.Bounds) } finally { $brush.Dispose() }
    $style = [Windows.Forms.TextFormatFlags]'HorizontalCenter,VerticalCenter,EndEllipsis'
    [Windows.Forms.TextRenderer]::DrawText($draw.Graphics,$sender.TabPages[$draw.Index].Text,$sender.Font,$draw.Bounds,$ink,$style)
    if ($active -and $sender.Focused) { $draw.DrawFocusRectangle() }
})
$chrome = New-Object Windows.Forms.TableLayoutPanel
$chrome.Dock = 'Fill'
$chrome.ColumnCount = 1
$chrome.RowCount = 2
[void]$chrome.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',48))
[void]$chrome.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
$form.Controls.Add($chrome)
$brand = New-Object Windows.Forms.Label
$brand.Text = 'PC Care  |  Windows preview'
$brand.Font = [Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold)
$brand.Dock = 'Fill'
$brand.TextAlign = 'MiddleLeft'
$brand.Padding = [Windows.Forms.Padding]::new(14,0,0,0)
$chrome.Controls.Add($brand,0,0)
$chrome.Controls.Add($tabs,0,1)


function New-Page([string]$Title,[string]$Intro) {
    $page = New-Object Windows.Forms.TabPage
    $page.Text = $Title
    $page.Padding = [Windows.Forms.Padding]::new(14)
    $page.BackColor = $navy
    $page.ForeColor = $foreground
    $page.UseVisualStyleBackColor = $false
    $tabs.TabPages.Add($page)
    $body = New-Object Windows.Forms.TableLayoutPanel
    $body.Dock = 'Fill'
    $body.ColumnCount = 1
    $body.RowCount = 5
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',48))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',52))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent',100))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',44))
    [void]$body.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute',34))
    $page.Controls.Add($body)
    $heading = New-Object Windows.Forms.Label
    $heading.Text = $Title
    $heading.Font = [Drawing.Font]::new('Segoe UI',21,[Drawing.FontStyle]::Bold)
    $heading.Dock = 'Fill'
    $body.Controls.Add($heading,0,0)
    $label = New-Object Windows.Forms.Label
    $label.Text = $Intro
    $label.Dock = 'Fill'
    $label.TextAlign = 'MiddleLeft'
    $label.Padding = [Windows.Forms.Padding]::new(12,0,12,0)
    $label.BackColor = $info
    $body.Controls.Add($label,0,1)
    $list = New-Object Windows.Forms.ListView
    $list.Dock = 'Fill'
    $list.View = 'Details'
    $list.FullRowSelect = $true
    $list.HideSelection = $false
    $list.MultiSelect = $false
    $list.HeaderStyle = 'Nonclickable'
    $list.BackColor = $panelColor
    $list.ForeColor = $foreground
    $list.AccessibleName = "$Title list"
    $body.Controls.Add($list,0,2)
    $buttons = New-Object Windows.Forms.FlowLayoutPanel
    $buttons.Dock = 'Fill'
    $body.Controls.Add($buttons,0,3)
    $status = New-Object Windows.Forms.Label
    $status.Dock = 'Fill'
    $status.AccessibleName = "$Title status"
    $status.ForeColor = $muted
    $status.TextAlign = 'MiddleLeft'
    $body.Controls.Add($status,0,4)
    return @{ List=$list; Buttons=$buttons; Status=$status }
}
function Add-Button($Page,[string]$Text,[scriptblock]$Click) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text
    $b.AutoSize = $true
    $b.MinimumSize = [Drawing.Size]::new(95,30)
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderColor = $info
    $b.BackColor = $blue
    $b.ForeColor = [Drawing.Color]::White
    $b.Add_Click($Click)
    $Page.Buttons.Controls.Add($b)
    return $b
}
function Set-Columns($List,[string[]]$Titles) {
    foreach ($title in $Titles) { [void]$List.Columns.Add($title) }
    $List.Add_SizeChanged({
        param($sender,$eventArgs)
        if ($sender.Columns.Count -ne 3) { return }
        $w = [Math]::Max(300,$sender.ClientSize.Width - 24)
        $sender.Columns[0].Width = [int]($w * 0.34)
        $sender.Columns[1].Width = [int]($w * 0.43)
        $sender.Columns[2].Width = [int]($w * 0.23)
    })
    $List.Columns[0].Width = 240
    $List.Columns[1].Width = 290
    $List.Columns[2].Width = 150
}
function Add-PcRow($Page,[string]$Title,[string]$Detail,[string]$State,[Drawing.Color]$StateColor) {
    $item = [Windows.Forms.ListViewItem]::new($Title)
    $item.UseItemStyleForSubItems = $false
    $item.ForeColor = $foreground
    $sub = $item.SubItems.Add($Detail)
    $sub.ForeColor = $muted
    $sub = $item.SubItems.Add($State)
    $sub.ForeColor = $StateColor
    [void]$Page.List.Items.Add($item)
}
function Confirm-Pc([string]$Message) {
    return [Windows.Forms.MessageBox]::Show($form,$Message,'PC Care',
        [Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,
        [Windows.Forms.MessageBoxDefaultButton]::Button2) -eq [Windows.Forms.DialogResult]::Yes
}
function Show-Problem($Page,$Failure) { $Page.Status.Text = 'No change: ' + $Failure.Exception.Message }

$watch = New-Page 'Background apps' 'Watch one app. PC Care ignores minimized or hidden windows and never ends an app automatically in this preview.'
Set-Columns $watch.List @('App','Executable','Status')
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
        Add-PcRow $watch ([IO.Path]::GetFileNameWithoutExtension($p.Path)) $p.Path ('Open | PID ' + $p.Id) $green
    }
}
[void](Add-Button $watch 'Refresh list' {
    try { Refresh-Apps } catch { Show-Problem $watch $_ }
})
[void](Add-Button $watch 'Watch selected' {
    try {
        if ($watch.List.SelectedIndices.Count -ne 1) { return }
        $i = $watch.List.SelectedIndices[0]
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
            default { 'Possible close | {0}s remaining for normal exit or reopen' -f [Math]::Max(0,[Math]::Ceiling((15000 - ($nowMs - $t.Since)) / 1000)) }
        }
    } catch {
        $script:target = $null
        $endButton.Enabled = $false
        Show-Problem $watch $_
    }
})
$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })

$startup = New-Page 'Startup' 'Disable or restore shortcuts in your personal Startup folder. Registry entries, services and shared shortcuts are unchanged.'
Set-Columns $startup.List @('App','Shortcut','Status')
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
        $color = if ($entry.Disabled) { $amber } else { $green }
        Add-PcRow $startup $entry.File.BaseName $entry.File.Name $label $color
    }
    $startup.Status.Text = "$($script:shortcuts.Count) shortcuts."
}
[void](Add-Button $startup 'Refresh list' {
    try { Refresh-Startup } catch { Show-Problem $startup $_ }
})
[void](Add-Button $startup 'Disable / restore...' {
    try {
        if ($startup.List.SelectedIndices.Count -ne 1) { return }
        $i = $startup.List.SelectedIndices[0]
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
Set-Columns $clean.List @('Item','Last modified','Size')
$clean.List.MultiSelect = $true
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
        Add-PcRow $clean $f.Name $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm') ('{0:N1} KB' -f ($f.Length / 1KB)) $foreground
    }
    $sum = $script:tempItems | Measure-Object -Property Length -Sum
    $bytes = if ($sum -and $sum.Count) { $sum.Sum } else { 0 }
    $clean.Status.Text = '{0} files shown | {1:N1} KB total | select files to recycle' -f $script:tempItems.Count,($bytes / 1KB)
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
