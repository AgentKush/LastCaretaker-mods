# Copy to paths.ps1 (git ignores it) and point these at your own folders.
$env:BLOOD              = 'C:\blood\bin\blood.exe'          # https://github.com/anomalyco/blood, 0.0.28
$env:BLOOD_CC           = 'C:\llvm\bin\clang.exe'
$env:BLOOD_LLVM_BIN     = 'C:\llvm\bin'
$env:LCP_PYTHON         = 'python'
$env:LCP_UE4SS_DLL      = 'C:\...\Voyage\Binaries\Win64\ue4ss\UE4SS.dll'
$env:LCP_MULTIPLAYER    = 'C:\src\Caretakers-Multiplayer'   # https://github.com/meigrafd/Caretakers-Multiplayer
# The rest is only for -Check.
$env:LCP_UE4SS_SOURCE   = 'C:\src\RE-UE4SS'                 # v4.0.0, with its submodules
$env:LCP_FMT            = 'C:\src\fmt\include'
$env:LCP_GAME_EXPORT    = 'C:\export'                       # your export: C:\export\Exports\Voyage\Content\...json
# $env:LCP_SCRIPT_READER = ''   # my own blueprint reader, not in this repo; without it fixes 31 and 32 aren't looked up
