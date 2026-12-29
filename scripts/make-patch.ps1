param(
    [string]$Compiler = (just --evaluate lin),
    [string]$Source,
    [string]$Destination,
    [uint64]$PatchId = 1
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tool = (Get-Command $Compiler -CommandType Application).Source
$meta = Join-Path $root '.lin/bin/tower.linmeta'
if (!(Test-Path -LiteralPath $meta)) { throw 'Run just baseline first.' }
if (!$Source) { $Source = Join-Path $root 'patches/bloom.lin.in' }
if (!$Destination) { $Destination = Join-Path $root '.lin/bin/bloom.lbc' }
if ($PatchId -eq 0) { throw 'Patch ID 0 is reserved for the native baseline.' }

# A stable cache per source layout avoids picking up files removed or renamed in the editor.
$files = @(Get-ChildItem -LiteralPath "$root/src","$root/rules" -Recurse -File -Filter '*.lin' |
    ForEach-Object { $_.FullName.Substring($root.Length + 1) } | Sort-Object)
$sha = [Security.Cryptography.SHA256]::Create()
$key = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($files -join '|')))).Replace('-', '')
$sha.Dispose()
$stage = Join-Path $root ('.lin/tmp/candidate-' + $key.Substring(0, 16))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
foreach ($file in $files + @('lin.toml','rules/lin.toml')) {
    $dest = Join-Path $stage $file
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $dest -Force
}
Copy-Item -LiteralPath $Source -Destination "$stage/rules/balance.lin" -Force
$out = Join-Path $stage ('bloom-' + [guid]::NewGuid().ToString('N') + '.lbc')
Push-Location -LiteralPath $stage
try {
    & $tool patch --baseline $meta --patch-id $PatchId -o $out
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $out)) { throw 'No compatible patch was generated.' }
} finally {
    Pop-Location
}
# Publish only after the compiler has closed the file.
Move-Item -LiteralPath $out -Destination $Destination -Force
