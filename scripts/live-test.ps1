param([string]$Compiler = (just --evaluate lin))
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tmp = [IO.Directory]::CreateDirectory((Join-Path $root '.lin/tmp')).FullName
# Exercise UTF-8 argv and file paths even when the project lives in an ASCII directory.
$stage = Join-Path $tmp ('live ' + [char]0x82d4 + [char]0x5149 + [char]::ConvertFromUtf32(0x1f344) + ' ' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$exe = Join-Path $root '.lin/bin/tower.exe'
function Read-GameHash {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($exe)))
    } finally {
        $sha.Dispose()
    }
}
$hash = Read-GameHash
$output = Join-Path $stage 'bloom.lbc'
$stdout = Join-Path $stage 'game.log'
$stderr = Join-Path $stage 'errors.log'
$proc = Start-Process -FilePath $exe -ArgumentList @('--live-test', ('"' + $stage + '"')) `
    -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
try {
    # Retain the native handle so Windows PowerShell can read ExitCode after the process exits.
    $null = $proc.Handle
    foreach ($id in @(1, 2)) {
        $limit = [DateTime]::UtcNow.AddSeconds(45)
        while (!(Test-Path -LiteralPath "$output.ready-$id")) {
            if ($proc.HasExited -or [DateTime]::UtcNow -ge $limit) { throw "No ready signal for patch $id." }
            Start-Sleep -Milliseconds 50
        }
        Write-Host "Game PID $($proc.Id) is ready. Compiling patch #$id."
        $file = if ($id -eq 1) { 'patches/bloom.lin.in' } else { 'tests/alternate.lin.in' }
        & "$PSScriptRoot/make-patch.ps1" -Compiler $Compiler -Source "$root/$file" -Destination $output -PatchId $id
    }
    if (!$proc.WaitForExit(45000)) { throw 'The game did not finish its live test.' }
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) { throw "Game live-test failed ($($proc.ExitCode))." }
    if ((Read-GameHash) -ne $hash) { throw 'The executable changed.' }
} finally {
    if (!$proc.HasExited) { [void]$proc.WaitForExit(46000) }
    $proc.Dispose()
    Get-Content -LiteralPath $stdout,$stderr
}
