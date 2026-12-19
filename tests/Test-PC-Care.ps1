#requires -Version 5.1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\Policy.ps1')
function Assert-Equal($Actual,$Expected,[string]$Name) {
    if ($Actual -cne $Expected) { throw "$Name expected $Expected, got $Actual" }
}
foreach ($file in Get-ChildItem -LiteralPath $root -Filter '*.ps1' -Recurse -File) {
    $tokens = $null
    $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if ($errors.Count) { throw ($errors | Out-String) }
}
Assert-Equal (Get-PcCloseState $true $true $true $true $false $false) 'Watching' 'Minimized visible window'
Assert-Equal (Get-PcCloseState $true $false $true $false $false $false) 'Ignored' 'Hidden but existing window'
Assert-Equal (Get-PcCloseState $true $false $false $true $false $false) 'Ignored' 'Minimized before disappearing'
Assert-Equal (Get-PcCloseState $true $false $false $false $false $false) 'Candidate' 'Possible close'
Assert-Equal (Get-PcCloseState $true $false $false $false $true $false) 'Waiting' 'Grace interval'
Assert-Equal (Get-PcCloseState $true $false $false $false $true $true) 'Review' 'Window gone after grace'
Assert-Equal (Get-PcCloseState $true $true $true $false $true $true) 'Watching' 'Reopened'
Assert-Equal (Get-PcCloseState $false $false $false $false $true $true) 'Exited' 'Normal exit'
Assert-Equal (Test-PcTarget 'C:\Windows\explorer.exe' 'C:\Windows' 1 1 100 200) $false 'System path'
Assert-Equal (Test-PcTarget 'C:\Tools\chrome.exe' 'C:\Windows' 1 1 100 200) $false 'Browser'
Assert-Equal (Test-PcTarget 'C:\Tools\Sample.exe' 'C:\Windows' 1 2 100 200) $false 'Other session'
Assert-Equal (Test-PcTarget 'C:\Tools\Sample.exe' 'C:\Windows' 1 1 200 200) $false 'Own PID'
Assert-Equal (Test-PcTarget 'C:\Tools\Sample.exe' 'C:\Windows' 1 1 100 200) $true 'Same-session desktop candidate'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('PC-Care-test-' + [guid]::NewGuid())
try {
    [void][IO.Directory]::CreateDirectory($fixture)
    $sample = Join-Path $fixture 'sample.tmp'
    [IO.File]::WriteAllText($sample,'test only')
    $cutoff = [datetime]::UtcNow.AddDays(-7)
    Assert-Equal (Test-PcTempItem (Get-Item -LiteralPath $sample) $fixture $cutoff) $false 'Recent temp file'
    [IO.File]::SetLastWriteTimeUtc($sample,[datetime]::UtcNow.AddDays(-8))
    Assert-Equal (Test-PcTempItem (Get-Item -LiteralPath $sample) $fixture $cutoff) $true 'Old temp file'
    Assert-Equal (Test-PcTempItem (Get-Item -LiteralPath $sample) (Join-Path $fixture 'other') $cutoff) $false 'Outside target'
    Assert-Equal (Test-PcTempItem (Get-Item -LiteralPath $fixture) $fixture $cutoff) $false 'No directories'
} finally {
    if ([IO.Directory]::Exists($fixture)) { [IO.Directory]::Delete($fixture,$true) }
}
'All PC Care policy and parser checks passed.'
