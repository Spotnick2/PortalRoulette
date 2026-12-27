<#
    deploy.ps1 - Deploy Portal Roulette (and optionally the dev probe) into
    the WoW: Forever AddOns folder.

    The addon's files are the git-tracked files outside the dev-only folders
    (tests, Tools, docs, .github, ...), copied with their folder structure,
    so untracked scratch folders never reach the client. The repo keeps
    `## Version: @project-version@` for the packager; the deployed TOC gets
    `## Version: dev`. A file the previous deploy wrote that is no longer
    tracked is removed.

    The embedded libraries LibGlass-1.0 and LibShowcase-1.0 each deploy
    through their own checkout's Tools\deploy.ps1. The third-party
    LibSharedScrollsNetwork-3.0 (github.com/exeDavid/LibSharedScrollsNetwork)
    has no deploy script: its shipped files are taken from the tag .pkgmeta
    pins, in its checkout (git archive, never the working tree).

    Which checkouts (#79): each library at its .pkgmeta pin, what the release
    ships. The shared Use-LibAt.ps1 -Pin -KeepSet makes clean cached copies at
    the pins and prints each one's commit; with -PassThru it sets nothing in
    the session. If a pin can't be resolved, nothing is deployed. What wins
    over the pin:
      - -LibGlass / -LibShowcase <path>;
      - then $env:LIBGLASS / $env:LIBSHOWCASE / $env:LIBSHAREDSCROLLS, so
        Use-LibAt.ps1 -Lib LibGlass -PR <n> -Deploy deploys that pull request.
    -SiblingLibs skips the pins, to try local library work: a library with
    neither is then the sibling checkout, on whatever branch it is.

    PortalRouletteProbe is a ForeverProbe module, so -Probe and -ProbeOnly
    deploy it through the ForeverProbe checkout's Tools\deploy.ps1 -Module
    ($env:FOREVERPROBE, else ..\ForeverProbe): the host first, then the probe,
    checked and stamped with the commit. It stops if that refuses.

    Usage:
        pwsh Tools/deploy.ps1                 # addon only
        pwsh Tools/deploy.ps1 -Probe          # addon + ForeverProbe + PortalRouletteProbe
        pwsh Tools/deploy.ps1 -ProbeOnly      # just ForeverProbe + PortalRouletteProbe
        pwsh Tools/deploy.ps1 -SiblingLibs    # with ..\LibGlass and ..\LibShowcase as they are
        pwsh Tools/deploy.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [switch]$Probe,
    [switch]$ProbeOnly,
    [switch]$SiblingLibs,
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
$AddOnsPath = (Resolve-Path -LiteralPath $AddOnsPath).ProviderPath
# Absolute too: ForeverProbe's deploy looks for luac beside it after changing
# folder (Codex, #83).
if (Test-Path -LiteralPath $Lua) { $Lua = (Resolve-Path -LiteralPath $Lua).ProviderPath }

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

# The libraries: the path passed as a parameter, the variable Use-LibAt.ps1
# sets, and the sibling checkout's folder. Files: a third-party library's, the
# ones the package ships.
$Libraries = @(
    @{ Name = "LibGlass-1.0"; Param = $LibGlass; Var = "LIBGLASS"; Folder = "LibGlass" },
    @{ Name = "LibShowcase-1.0"; Param = $LibShowcase; Var = "LIBSHOWCASE"; Folder = "LibShowcase" },
    @{ Name = "LibSharedScrollsNetwork-3.0"; Param = ""; Var = "LIBSHAREDSCROLLS"; Folder = "LibSharedScrollsNetwork"
       Files = @("lib.xml", "LibSharedScrollsNetwork-3.0.lua", "LibStub\LibStub.lua", "LICENSE") }
)

function Get-LibraryPin([string]$Name) {
    $pkg = Get-Content (Join-Path $RepoRoot ".pkgmeta") -Raw
    $m = [regex]::Match($pkg, "Libs/" + [regex]::Escape($Name) + ":\s*\r?\n\s*url: [^\r\n]+\r?\n\s*tag: (\S+)")
    if (-not $m.Success) { throw "no tag pin for $Name in .pkgmeta; nothing was deployed" }
    return $m.Groups[1].Value
}

# Each library's checkout, all found before anything is copied. Without
# -SiblingLibs, one that isn't passed must come back from Use-LibAt.ps1, or the
# deploy stops here: never a silent sibling.
function Resolve-Libraries {
    $pins = $null
    if ($SiblingLibs) {
        Write-Host "-SiblingLibs: not at the .pkgmeta pins" -ForegroundColor Yellow
    } else {
        $useLibAt = "C:\Projects\WoW\References\Tools\Use-LibAt.ps1"
        Write-Host "Libraries at their .pkgmeta pins (-SiblingLibs for the sibling checkouts):" -ForegroundColor Cyan
        # A library passed as a parameter needs no pin: its variable holds the
        # path during the call, so -KeepSet skips it, then goes back.
        $before = @{}
        foreach ($lib in $Libraries | Where-Object { $_.Param }) {
            $before[$lib.Var] = [Environment]::GetEnvironmentVariable($lib.Var)
            [Environment]::SetEnvironmentVariable($lib.Var, $lib.Param)
        }
        try {
            $global:LASTEXITCODE = 0
            $pins = & $useLibAt -Repo $RepoRoot -Pin -KeepSet -PassThru |
                Where-Object { $_ -is [Collections.IDictionary] } | Select-Object -Last 1
            if ($LASTEXITCODE -ne 0) { $pins = $null }
        } catch {
            Write-Host $_.Exception.Message -ForegroundColor Red
        } finally {
            # A $null passed to SetEnvironmentVariable arrives as "", which
            # leaves the variable set and empty in the caller's session.
            foreach ($var in $before.Keys) {
                if ($null -eq $before[$var]) { Remove-Item "Env:$var" -ErrorAction SilentlyContinue }
                else { [Environment]::SetEnvironmentVariable($var, $before[$var]) }
            }
        }
        $missing = @($Libraries | Where-Object { -not $_.Param -and -not ($pins -and $pins[$_.Var]) } | ForEach-Object { $_.Name })
        if ($missing) {
            throw "the libraries' pins could not be resolved by $useLibAt (no $($missing -join ', ')); nothing was deployed (-SiblingLibs deploys the sibling checkouts)"
        }
    }
    foreach ($lib in $Libraries) {
        $envValue = [Environment]::GetEnvironmentVariable($lib.Var)
        $lib.Root, $from = if ($lib.Param) { $lib.Param, "passed as a parameter" }
            elseif ($pins) { $pins[$lib.Var], $null }   # Use-LibAt.ps1 printed it
            elseif ($envValue) { $envValue, "`$env:$($lib.Var) is set" }
            else { (Join-Path (Split-Path -Parent $RepoRoot) $lib.Folder), "the sibling checkout" }
        if ($from) { Write-Host "  $($lib.Name): $($lib.Root) ($from)" -ForegroundColor Cyan }
        $needs = if ($lib.Files) { ".git" } else { "Tools\deploy.ps1" }
        if (-not (Test-Path -LiteralPath (Join-Path $lib.Root $needs))) {
            throw "$($lib.Name) checkout not found at $($lib.Root); nothing was deployed"
        }
        $lib.Pin = Get-LibraryPin $lib.Name
        if ($lib.Files) {
            git -C $lib.Root rev-parse --verify --quiet "$($lib.Pin)^{commit}" | Out-Null
            if ($LASTEXITCODE -ne 0) {
                throw "$($lib.Name) checkout at $($lib.Root) has no tag $($lib.Pin) (git -C $($lib.Root) fetch --tags); nothing was deployed"
            }
        }
    }
}

# What the packager ships is the .pkgmeta tag. Another checkout is legitimate
# (trying a library change), but the in-game check then isn't of the release:
# say so.
function Write-PinStatus($Lib) {
    $want = git -C $Lib.Root rev-parse --verify --quiet "$($Lib.Pin)^{commit}" 2>$null
    $head = git -C $Lib.Root rev-parse HEAD 2>$null
    $dirty = git -C $Lib.Root status --porcelain 2>$null
    if (-not $want -or $want -ne $head -or $dirty) {
        Write-Host "  WARNING: $($Lib.Name) at $($Lib.Root) is not at the .pkgmeta pin ($($Lib.Pin))$(if ($dirty) { ', or has uncommitted changes' }): this deploy tests a library the release won't ship" -ForegroundColor Yellow
    }
}

function Deploy-Library($Lib) {
    Write-PinStatus $Lib
    & pwsh -NoProfile -File (Join-Path $Lib.Root "Tools\deploy.ps1") -Addon $AddonName -AddOnsPath $AddOnsPath -Lua $Lua
    if ($LASTEXITCODE -ne 0) { throw "$($Lib.Name) deploy refused; $AddonName's own files were not touched" }
}

# A third-party library: the files the package ships (as .pkgmeta's ignore
# list leaves them), taken from the pinned tag itself (git archive), never
# the working tree, and all checked in a staging folder before the deployed
# copy is replaced whole (Codex, #74). Nothing stale stays.
function Deploy-ExternalLibrary($Lib) {
    $Name, $root, $tag, $Files = $Lib.Name, $Lib.Root, $Lib.Pin, $Lib.Files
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

    # Libraries first: a refusal there leaves the addon's own files untouched.
    Resolve-Libraries
    foreach ($lib in $Libraries) {
        if ($lib.Files) { Deploy-ExternalLibrary $lib } else { Deploy-Library $lib }
    }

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
    & pwsh -NoProfile -File $fpDeploy -AddOnsPath $AddOnsPath -Module (Join-Path $RepoRoot "Tools\PortalRouletteProbe") -Lua $Lua
    if ($LASTEXITCODE -ne 0) { Write-Error "the probe deploy failed (see ForeverProbe's message above)"; exit 1 }
}

if (-not $ProbeOnly) { Deploy-Addon }
if ($Probe -or $ProbeOnly) { Deploy-Probe }

Write-Host ""
Write-Host "Done. In game:  /console scriptErrors 1  then  /reload" -ForegroundColor Green
if ($Probe -or $ProbeOnly) { Write-Host "Probe: /fp pr lists its commands, /fp steps its procedures; its lines are in /fp" -ForegroundColor Green }
Write-Host "Check the AddOn list: enabled AND not flagged out of date." -ForegroundColor Green
