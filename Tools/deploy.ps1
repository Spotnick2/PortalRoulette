<#
    deploy.ps1 - Deploy Portal Roulette (and optionally the dev probe) into
    the WoW: Forever AddOns folder.

    The addon's files are the git-tracked files outside the dev-only folders
    (tests, Tools, docs, .github, ...), copied with their folder structure,
    so untracked scratch folders never reach the client. The repo keeps
    `## Version: @project-version@` for the packager; the deployed TOC gets
    `## Version: dev`. A file the previous deploy wrote that is no longer
    tracked is removed.

    Embedded libraries come from sibling checkouts, each through its own
    Tools\deploy.ps1, and only once the TOC loads them:
      - LibGlass-1.0     ($env:LIBGLASS or -LibGlass, else ..\LibGlass)
      - LibShowcase-1.0  ($env:LIBSHOWCASE or -LibShowcase, else ..\LibShowcase)
    A third-party library has no deploy script: its shipped files are taken
    from the tag .pkgmeta pins, in a sibling checkout (git archive, never the
    working tree):
      - LibSharedScrollsNetwork-3.0  ($env:LIBSHAREDSCROLLS, else
        ..\LibSharedScrollsNetwork; github.com/exeDavid/LibSharedScrollsNetwork)

    PortalRouletteProbe is a ForeverProbe module, so -Probe and -ProbeOnly
    deploy it through the ForeverProbe checkout's Tools\deploy.ps1 -Module
    ($env:FOREVERPROBE, else ..\ForeverProbe): the host first, then the probe,
    checked and stamped with the commit. It stops if that refuses.

    Usage:
        pwsh Tools/deploy.ps1                 # addon only
        pwsh Tools/deploy.ps1 -Probe          # addon + ForeverProbe + PortalRouletteProbe
        pwsh Tools/deploy.ps1 -ProbeOnly      # just ForeverProbe + PortalRouletteProbe
        pwsh Tools/deploy.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [switch]$Probe,
    [switch]$ProbeOnly,
    [string]$LibGlass = "",
    [string]$LibShowcase = "",
    [string]$Lua = "C:\Program Files (x86)\Lua\5.1\lua.exe"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$AddonName = "PortalRoulette"
$DevOnly = @("tests/", "Tools/", "docs/", ".github/", ".claude/")
$DevFiles = @(".gitignore", ".gitattributes", ".pkgmeta", "AGENTS.md", "CLAUDE.md", "README.md", "README.curseforge.md", "CHANGELOG.md")
$ForeverProbe = if ($env:FOREVERPROBE) { $env:FOREVERPROBE } else { Join-Path (Split-Path -Parent $RepoRoot) "ForeverProbe" }

if (-not (Test-Path $AddOnsPath)) {
    Write-Error "AddOns path not found: $AddOnsPath"
    exit 1
}

function Get-ShippedFiles {
    Push-Location $RepoRoot
    try {
        $files = @(git ls-files)
        if ($LASTEXITCODE -ne 0) { throw "git ls-files failed" }
    } finally { Pop-Location }
    return @($files | Where-Object {
        $f = $_
        -not ($DevFiles -contains $f) -and -not ($DevOnly | Where-Object { $f.StartsWith($_) })
    })
}

function Deploy-Library {
    param([string]$Name, [string]$Root, [string]$EnvValue, [string]$Folder)
    $toc = Get-Content (Join-Path $RepoRoot "$AddonName.toc") -Raw
    if ($toc -notmatch [regex]::Escape("Libs\$Name")) { return }
    if (-not $Root) { $Root = $EnvValue }
    if (-not $Root) { $Root = Join-Path (Split-Path -Parent $RepoRoot) $Folder }
    $script = Join-Path $Root "Tools\deploy.ps1"
    if (-not (Test-Path -LiteralPath $script)) {
        throw "$Name checkout not found at $Root. Clone it next to this repository, or pass its path."
    }
    & pwsh -NoProfile -File $script -Addon $AddonName -AddOnsPath $AddOnsPath -Lua $Lua
    if ($LASTEXITCODE -ne 0) { throw "$Name deploy refused; $AddonName was not touched" }
}

# A third-party library: the files the package ships (as .pkgmeta's ignore
# list leaves them), taken from the pinned tag itself (git archive), never
# the working tree, and all checked in a staging folder before the deployed
# copy is replaced whole (Codex, #74). Nothing stale stays.
function Deploy-ExternalLibrary {
    param([string]$Name, [string]$EnvValue, [string]$Folder, [string[]]$Files)
    $toc = Get-Content (Join-Path $RepoRoot "$AddonName.toc") -Raw
    if ($toc -notmatch [regex]::Escape("Libs\$Name")) { return }
    $root = if ($EnvValue) { $EnvValue } else { Join-Path (Split-Path -Parent $RepoRoot) $Folder }
    if (-not (Test-Path -LiteralPath (Join-Path $root ".git"))) {
        throw "$Name checkout not found at $root. Clone it next to this repository."
    }
    $pkg = Get-Content (Join-Path $RepoRoot ".pkgmeta") -Raw
    $m = [regex]::Match($pkg, "Libs/" + [regex]::Escape($Name) + ":\s*\r?\n\s*url: [^\r\n]+\r?\n\s*tag: (\S+)")
    if (-not $m.Success) { throw "no tag pin for $Name in .pkgmeta" }
    $tag = $m.Groups[1].Value
    git -C $root rev-parse --verify --quiet "$tag^{commit}" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "$Name checkout at $root has no tag $tag (git -C $root fetch --tags)" }
    $stage = Join-Path ([IO.Path]::GetTempPath()) ("portalroulette-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory $stage | Out-Null
    try {
        $tar = Join-Path $stage "pinned.tar"
        $paths = @($Files | ForEach-Object { $_ -replace '\\', '/' })
        git -C $root archive --format=tar -o $tar $tag -- @paths
        if ($LASTEXITCODE -ne 0) { throw "$Name : git archive of $tag failed (a file missing at the tag?)" }
        $extracted = Join-Path $stage "files"
        New-Item -ItemType Directory $extracted | Out-Null
        # Windows' own bsdtar: from Git Bash, PATH finds GNU tar first, which
        # reads "C:\..." as a remote host and fails.
        $tarExe = Join-Path $env:SystemRoot "System32\tar.exe"
        if (-not (Test-Path -LiteralPath $tarExe)) { $tarExe = "tar" }
        & $tarExe -xf $tar -C $extracted
        if ($LASTEXITCODE -ne 0) { throw "$Name : extracting $tag failed" }
        foreach ($f in $Files) {
            if (-not (Test-Path -LiteralPath (Join-Path $extracted $f))) { throw "$Name is missing $f at $tag" }
        }
        $dest = Join-Path $AddOnsPath "$AddonName\Libs\$Name"
        if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
        New-Item -ItemType Directory -Force $dest | Out-Null
        Copy-Item -Path (Join-Path $extracted "*") -Destination $dest -Recurse -Force
    } finally {
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host "Deploying $Name $tag -> $dest ($($Files.Count) files, from the tag)" -ForegroundColor Cyan
}

function Deploy-Addon {
    $dest = Join-Path $AddOnsPath $AddonName
    $files = Get-ShippedFiles
    foreach ($f in $files) {
        if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot $f))) { throw "tracked file missing on disk: $f" }
    }

    # Libraries first: a refusal there leaves the deployed addon untouched.
    Deploy-Library -Name "LibGlass-1.0" -Root $LibGlass -EnvValue $env:LIBGLASS -Folder "LibGlass"
    Deploy-Library -Name "LibShowcase-1.0" -Root $LibShowcase -EnvValue $env:LIBSHOWCASE -Folder "LibShowcase"
    Deploy-ExternalLibrary -Name "LibSharedScrollsNetwork-3.0" -EnvValue $env:LIBSHAREDSCROLLS `
        -Folder "LibSharedScrollsNetwork" `
        -Files @("lib.xml", "LibSharedScrollsNetwork-3.0.lua", "LibStub\LibStub.lua", "LICENSE")

    Write-Host "Deploying $AddonName -> $dest" -ForegroundColor Cyan
    New-Item -ItemType Directory -Force $dest | Out-Null
    foreach ($f in $files) {
        $src = Join-Path $RepoRoot $f
        $target = Join-Path $dest $f
        $dir = Split-Path -Parent $target
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
        if ($f -like "*.toc") {
            (Get-Content -LiteralPath $src -Raw) -replace '## Version: @project-version@', '## Version: dev' |
                Set-Content -LiteralPath $target -NoNewline
        } else {
            Copy-Item -LiteralPath $src -Destination $target -Force
        }
    }
    Write-Host "  $($files.Count) files"

    # Remove what an earlier deploy wrote and git no longer tracks. Libs\ is
    # owned by the library deploys.
    $manifest = Join-Path $dest ".portalroulette-deploy.txt"
    if (Test-Path $manifest) {
        foreach ($old in Get-Content $manifest) {
            if ($old -and -not ($files -contains $old)) {
                $p = Join-Path $dest $old
                if (Test-Path -LiteralPath $p) {
                    Write-Host "  removing stale $old" -ForegroundColor DarkYellow
                    Remove-Item -LiteralPath $p -Force
                }
            }
        }
    }
    $files | Set-Content $manifest
}

function Deploy-Probe {
    # The host first: the probe has ## Dependencies: ForeverProbe, so without
    # it the client loads no PortalRouletteProbe at all.
    $fpDeploy = Join-Path $ForeverProbe "Tools\deploy.ps1"
    if (-not (Test-Path -LiteralPath $fpDeploy)) {
        Write-Error "ForeverProbe checkout not found at $ForeverProbe (clone github.com/Spotnick2/ForeverProbe there, or set `$env:FOREVERPROBE)"
        exit 1
    }
    # The absolute path: .NET's ParseFile reads relative to the process's
    # directory, not the shell's location, so a relative $env:FOREVERPROBE
    # after a Set-Location would be misread.
    $fpDeploy = (Resolve-Path -LiteralPath $fpDeploy).ProviderPath
    # An older checkout's script has no -Module: it would put the argument in
    # $args, deploy only the host and exit 0, leaving the probe missing or
    # stale. Read its param block (parsed, never run) and stop first.
    $tokens = $null; $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($fpDeploy, [ref]$tokens, [ref]$parseErrors)
    $params = @()
    if ($ast.ParamBlock) { $params = $ast.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath } }
    if ($params -notcontains "Module") {
        Write-Error "ForeverProbe at $ForeverProbe is too old: its Tools\deploy.ps1 has no -Module (ForeverProbe#47). Update the checkout (git pull) and deploy again."
        exit 1
    }
    # ForeverProbe's deploy.ps1 -Module deploys the host, then checks the module
    # (its TOC, listed files, luac -p), copies it, stamps its TOC, lints its
    # globals and removes files it no longer lists. Its own message says where
    # a refusal stopped.
    & pwsh -NoProfile -File $fpDeploy -AddOnsPath $AddOnsPath -Module (Join-Path $RepoRoot "Tools\PortalRouletteProbe")
    if ($LASTEXITCODE -ne 0) { Write-Error "the probe deploy failed (see ForeverProbe's message above)"; exit 1 }
}

if (-not $ProbeOnly) { Deploy-Addon }
if ($Probe -or $ProbeOnly) { Deploy-Probe }

Write-Host ""
Write-Host "Done. In game:  /console scriptErrors 1  then  /reload" -ForegroundColor Green
if ($Probe -or $ProbeOnly) { Write-Host "Probe: /fp pr lists its commands, /fp steps its procedures; its lines are in /fp" -ForegroundColor Green }
Write-Host "Check the AddOn list: enabled AND not flagged out of date." -ForegroundColor Green
