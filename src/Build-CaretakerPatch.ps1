# Builds CaretakerPatch\dlls. Set up src\paths.ps1 first (see paths.example.ps1).
# -Check also compares each fix's "wrong" value with your own export of the game's data, and runs the tests,
# which start from those values.
param([switch]$Check)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\paths.ps1"
$env:BLOOD_CPU = 'x86-64' # runs on every 64-bit PC, not only on this one
$here = Join-Path $PSScriptRoot 'CaretakerPatch'
New-Item -ItemType Directory -Force "$here\out", "$here\connector\out" | Out-Null
Push-Location "$here\core"
try { & $env:BLOOD build lcp_core --emit cdylib --emit-header '..\out\lcp_core.h' -o '..\out\lcp_core.dll'; if ($LASTEXITCODE) { throw 'the Blood part did not build' } }
finally { Pop-Location }
if ($Check) {
    & $env:LCP_PYTHON -X utf8 -B "$here\connector\wrong.py"
    if ($LASTEXITCODE) { throw 'a fix does not match the export, or the export was not found (see above)' }
    & $env:LCP_PYTHON -X utf8 -B "$here\connector\make.py" $env:LCP_UE4SS_DLL
    if ($LASTEXITCODE) { throw 'the build or a test failed' }
}
else {
    & $env:LCP_PYTHON -X utf8 -B "$here\connector\make.py" $env:LCP_UE4SS_DLL --no-tests
    if ($LASTEXITCODE) { throw 'the connector did not build' }
    'Built. The tests were NOT run: they need -Check.'
}
