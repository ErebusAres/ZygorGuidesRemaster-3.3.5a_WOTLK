[CmdletBinding()]
param(
    [string]$LiveRoot,
    [string]$Lua = 'lua',
    [string]$Lua51Python,
    [string]$Lua51ModulePath,
    [switch]$Candidate,
    [switch]$Modules,
    [string[]]$ExpectedChange = @()
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$addon = Join-Path $repo 'ZygorGuidesViewerRM'
if ($Lua51ModulePath -and -not $Lua51Python) { throw '-Lua51ModulePath requires -Lua51Python.' }
if ($Lua51ModulePath) { $Lua51ModulePath = (Resolve-Path -LiteralPath $Lua51ModulePath).Path }

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program exited with code ${LASTEXITCODE}: $($Arguments -join ' ')" }
}

Push-Location $repo
try {
    $changes = @(
        Invoke-Checked git @('diff', 'HEAD', '--no-renames', '--name-only')
        Invoke-Checked git @('ls-files', '--others', '--exclude-standard')
    ) | Sort-Object -Unique
    $expected = @($ExpectedChange | Sort-Object -Unique)
    $difference = @(Compare-Object @($expected) @($changes))
    if ($difference.Count) {
        $details = $difference | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }
        throw "Change list does not match (-ExpectedChange: <= missing, => unexpected): $($details -join '; ')"
    }
    Invoke-Checked git @('diff', 'HEAD', '--check')
    if ($Modules) {
        if ($LiveRoot) { throw 'Module packages run offline only; do not supply -LiveRoot.' }
        if (-not $Lua51Python) { throw 'Module packages require the Lua 5.1 runner.' }
        Invoke-Checked node @('tools/modules/build.mjs','--verify')
        $moduleArgs = @('tools/release/check-lua51.py',$addon,'--package','candidate/AddOns')
        if ($Lua51ModulePath) { $moduleArgs += @('--module-path',$Lua51ModulePath) }
        Invoke-Checked $Lua51Python ($moduleArgs + @('--tests','tools/modules/verify.lua'))
    }
    $count = [int](Invoke-Checked git @('rev-list', '--count', 'HEAD'))
    $revision = $count + [int]$Candidate.IsPresent
    $version = "3.1.$revision"

    $ver = Get-Content -Raw -LiteralPath (Join-Path $addon 'Ver.lua')
    if ($ver -notmatch '(?m)^ZygorGuidesViewer\.version\s*=\s*"3\.1\."\s*\.\.\s*ZygorGuidesViewer\.revision\s*$') {
        throw 'Ver.lua should use the 3.1 series.'
    }
    if ($ver -notmatch "(?m)^ZygorGuidesViewer\.revision\s*=\s*$revision\s*$") {
        throw "Ver.lua revision should be $revision for this check."
    }
    if ($ver -notmatch '(?m)^ZygorGuidesViewer\.date\s*=\s*"\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} -0[56]:00"\s*$') {
        throw 'Ver.lua is missing a Central timestamp.'
    }
    $toc = Get-Content -Raw -LiteralPath (Join-Path $addon 'ZygorGuidesViewerRM.toc')
    if ($toc -notmatch "(?m)^## Version:\s*$([regex]::Escape($version))\s*$") {
        throw "TOC version should be $version."
    }
    $headings = @(Select-String -LiteralPath 'README.md' -Pattern '^### Revision ')
    if ($headings.Count -lt 5 -or $headings.Count -gt 6 -or $headings[0].Line -ne "### Revision $revision - $version") {
        throw "README should show $version first and retain five or six revisions."
    }
    Write-Host "Release metadata and change list pass for $version."

    $tests = @(Invoke-Checked git @('ls-files', '--cached', '--others', '--exclude-standard', '--', 'tools/**/test_*.lua') | Sort-Object -Unique)
    if (-not $tests.Count) { throw 'No maintained Lua tests found.' }
    $addonChanges = @($changes | Where-Object { $_ -cmatch '^ZygorGuidesViewerRM/' } | ForEach-Object { $_.Substring('ZygorGuidesViewerRM/'.Length) })
    $compareFiles = @($addonChanges + 'Ver.lua' + 'ZygorGuidesViewerRM.toc' | Sort-Object -Unique)
    $roots = @($addon)
    if ($LiveRoot) {
        $live = (Resolve-Path -LiteralPath $LiveRoot).Path
        foreach ($file in $compareFiles) {
            $a = Join-Path $addon $file
            $b = Join-Path $live $file
            $inRepo = Test-Path -LiteralPath $a -PathType Leaf
            $inLive = Test-Path -LiteralPath $b -PathType Leaf
            if ($inRepo -ne $inLive -or ($inRepo -and (Get-FileHash -LiteralPath $a).Hash -ne (Get-FileHash -LiteralPath $b).Hash)) {
                throw "Live/repository mismatch: $file"
            }
        }
        Write-Host "Live/repository parity: $($compareFiles.Count) paths."
        $roots += $live
    } else {
        Write-Warning 'Live checks skipped: no -LiveRoot supplied.'
    }

    foreach ($root in $roots) {
        $syntax = @($compareFiles | Where-Object { $_ -like '*.lua' } | ForEach-Object { Join-Path $root $_ } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
        foreach ($file in $syntax) {
            'assert(loadfile(arg[1]))' | & $Lua '-' $file
            if ($LASTEXITCODE -ne 0) { throw "Lua syntax failed: $file" }
        }
        foreach ($test in $tests) { Invoke-Checked $Lua @($test, $root) }
        Write-Host "$($tests.Count) Lua regressions passed: $root"
        if ($Lua51Python) {
            $args51 = @((Join-Path $PSScriptRoot 'check-lua51.py'), $root)
            if ($Lua51ModulePath) { $args51 += @('--module-path', $Lua51ModulePath) }
            Invoke-Checked $Lua51Python ($args51 + @('--syntax') + $syntax + @('--tests') + $tests)
        }
    }
    if (-not $Lua51Python) {
        Write-Warning 'Lua 5.1 compatibility checks skipped: no -Lua51Python supplied.'
    }
} finally {
    Pop-Location
}
