<#
.SYNOPSIS
  Seed sweep harness: generate the pinned single-map runner over many
  seed words, classify failures, and report a pass rate so generator
  health can be tracked statistically instead of by one lucky seed.

.DESCRIPTION
  Uses a scratch runner directory (a full copy of the generator with
  obsidian-headless.exe, default %TEMP%\opencode\q2checks-single).
  Per seed it rewrites the ob_get_random_words/ob_get_password
  override at the tail of the runner's scripts/obsidian.lua, runs a
  headless generation, then parses leakcheck.status.txt + LOGS.txt.

  Without -Compile the sweep runs generation+checks only (q2tool is
  pointed at a nonexistent path, so BSP compilation/leaks are NOT
  detected and the resulting "compilation failed" check errors are
  ignored in classification).  With -Compile it uses the real
  q2tool: slower, but catches leaks and gives true pass/fail.

.EXAMPLE
  .\tools\seed_sweep.ps1 -Count 12
  .\tools\seed_sweep.ps1 -Seeds Alpha,Bravo,Charlie -Compile -OutFile sweep.csv
#>
param(
    [string]$Runner = "$env:TEMP\opencode\q2checks-single",
    [string[]]$Seeds = @(),
    [int]$Count = 8,
    [int]$Stride = 7919,
    [int]$StartIndex = 1000,
    [switch]$Compile,
    [switch]$Determinism,
    [switch]$VisualReview,
    [string]$FailDir = "",
    [string]$OutFile = ""
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path $PSScriptRoot -Parent
$exe = Join-Path $Runner "obsidian-headless.exe"
$obsidianLua = Join-Path $Runner "scripts\obsidian.lua"
if (-not (Test-Path $exe)) { throw "runner exe not found: $exe (copy the generator build + scripts/games there first)" }
if (-not (Test-Path $obsidianLua)) { throw "runner obsidian.lua not found: $obsidianLua" }

# --- seed words -------------------------------------------------------------
if ($Seeds.Count -eq 0) {
    $wordsFile = Join-Path $repoRoot "data\text\random_words_en_m.lua"
    $words = [regex]::Matches((Get-Content $wordsFile -Raw), '"([a-z]+)"') |
        ForEach-Object { $_.Groups[1].Value }
    if ($words.Count -eq 0) { throw "no seed words read from $wordsFile" }
    $Seeds = @()
    for ($i = 0; $i -lt $Count; $i++) {
        $idx = ($StartIndex + $i * $Stride) % $words.Count
        $w = $words[$idx]
        $Seeds += $w.Substring(0,1).ToUpper() + $w.Substring(1)
    }
}

# --- run one seed -----------------------------------------------------------
# NOTE: read/write obsidian.lua as Latin-1 so the round-trip is
# byte-preserving (UTF-8 re-encoding corrupts non-ASCII comments).
$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$origBytes = [System.IO.File]::ReadAllBytes($obsidianLua)
$results = @()
try {
    foreach ($seed in $Seeds) {
        $script = $latin1.GetString($origBytes)
        # strip only tail-appended one-line overrides (the body's own
        # ob_get_random_words definition must survive)
        $lines = @($script -split "`r?`n")
        while ($lines.Count -gt 0) {
            $last = $lines[-1].Trim()
            if ($last -match '^function ob_get_(random_words|password)\(\) return ' -or $last -eq "") {
                $lines = $lines[0..($lines.Count - 2)]
            } else { break }
        }
        $script = $lines -join "`r`n"
        $script += "`r`nfunction ob_get_random_words() return '$seed' end`r`n"
        $script += "function ob_get_password() return '$seed' end`r`n"
        [System.IO.File]::WriteAllBytes($obsidianLua, $latin1.GetBytes($script))
        Remove-Item (Join-Path $Runner "leakcheck.status.txt") -ErrorAction SilentlyContinue

        $env:TAK4TOOL = if ($Compile) { 'C:\Users\PC\quake2\q2tool.exe' } else { 'C:\nonexistent\q2tool.exe' }
        $env:TAK4TOOL_FLAGS = '-bsp -qbsp -vis -fast'
        $env:TAK4_BASEDIR = 'C:\Users\PC\quake2\baseq2'
        $env:TAK4_GAMEDIR = 'C:\Users\PC\quake2'
        $env:TAK4_STRICT_NAV = '1'

        $outLog = Join-Path $Runner "sweep-out.log"
        $errLog = Join-Path $Runner "sweep-err.log"
        $proc = Start-Process $exe -WorkingDirectory $Runner `
            -ArgumentList '-b','leakcheck.pak','-v' `
            -RedirectStandardOutput $outLog -RedirectStandardError $errLog -PassThru
        if (-not $proc.WaitForExit(300000)) { $proc.Kill(); $proc.WaitForExit() }

        $statusPath = Join-Path $Runner "leakcheck.status.txt"
        $logsPath = Join-Path $Runner "LOGS.txt"
        $status = if (Test-Path $statusPath) { Get-Content $statusPath } else { @() }
        $logs = if (Test-Path $logsPath) { Get-Content $logsPath -Raw } else { "" }
        $statusText = $status -join "`n"

        $phase = if ($statusText -match '(?m)^phase=(.*)$') { $Matches[1].Trim() } else { "?" }
        $errors = if ($statusText -match '(?m)^check_errors=(\d+)') { [int]$Matches[1] } else { -1 }
        $elapsed = if ($statusText -match '(?m)^elapsed=(\d+)') { [int]$Matches[1] } else { -1 }

        # failure classification (first match wins)
        $errLines = $status | Where-Object { $_ -match '^check=ERROR' }
        if (-not $Compile) {
            $errLines = $errLines | Where-Object { $_ -notmatch 'compilation failed' }
        }
        $class = "ok"
        if ($logs -match 'ERROR MESSAGE') { $class = "lua-error" }
        elseif ($errLines -match 'incomplete elevator|shootable movewith|would not be touchable|path missing corner|elevator has fewer') { $class = "machinery" }
        elseif ($errLines -match 'exit unreachable|exit blocked') { $class = "nav" }
        elseif ($errLines -match 'missing planned key') { $class = "quest" }
        elseif ($errLines -match 'compilation failed') { $class = "leak" }
        elseif ($errLines) { $class = "check" }
        elseif ($Compile -and $phase -ne "done") { $class = "incomplete" }
        else { $class = "ok" }
        # without -Compile, phase is always "failed" (no q2tool), so a
        # clean generation with only compilation errors counts as ok
        if (-not $Compile -and $class -eq "incomplete") { $class = "ok" }

        if ($VisualReview) {
            if ($class -eq "ok" -and $phase -eq "done") {
                $map4 = Join-Path $Runner "leakcheck_build\maps\4TAK_04.map"
                if (-not (Test-Path $map4)) { throw "map 4 export not found: $map4" }
                & node (Join-Path $repoRoot "tools\4TAKbrush\review.js") $map4
                if ($LASTEXITCODE -ne 0) { throw "visual review failed for $map4" }

                $reviewKey = [regex]::Replace($seed, '[^A-Za-z0-9._-]', '_')
                $reviewDir = Join-Path (Join-Path $Runner "visual-review") $reviewKey
                New-Item -ItemType Directory -Force $reviewDir | Out-Null
                foreach ($suffix in @(".map", ".review.html", ".review.json", ".review.png")) {
                    Copy-Item (Join-Path (Split-Path $map4 -Parent) "4TAK_04$suffix") $reviewDir -Force
                }
                $reviewJson = Join-Path $reviewDir "4TAK_04.review.json"
                $report = Get-Content $reviewJson -Raw | ConvertFrom-Json
                $report.map = Join-Path $reviewDir "4TAK_04.map"
                $report | ConvertTo-Json -Depth 100 |
                    Set-Content -Path $reviewJson -Encoding utf8
            } else {
                Write-Warning "Skipping map-4 visual review for $seed ($class, phase=$phase)"
            }
        }

        $rerolls = ([regex]::Matches($logs, 'RETRYING MAP')).Count
        $metrics = ""
        if ($logs -match '4TAK layout metrics: reachable=(\S+) bypass=(\d+) avoidable=([\d.]+) pathlen=(\d+) deadends=(\d+) loops=(\d+) blocked_doors=(\d+)') {
            $metrics = "reach=$($Matches[1]) bypass=$($Matches[2]) avoid=$($Matches[3]) len=$($Matches[4]) dead=$($Matches[5]) loops=$($Matches[6]) blocked=$($Matches[7])"
        }

        # map hash (determinism check compares the first seed's rerun).
        # Canonicalized over sorted lines: brush emission order varies
        # run-to-run (Lua hash iteration), content must not.
        $mapHash = ""
        $mapFile = Get-ChildItem (Join-Path $Runner "leakcheck_build\maps\*.map") -ErrorAction SilentlyContinue |
            Sort-Object Length -Descending | Select-Object -First 1
        if ($mapFile) {
            $sorted = (Get-Content $mapFile.FullName) | Sort-Object
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($sorted -join "`n")
            $sha = [System.Security.Cryptography.SHA256]::Create()
            $mapHash = ([System.BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-','').Substring(0, 12)
        }
        if ($results.Count -eq 0) { $script:firstHash = $mapHash; $script:firstSeed = $seed }

        # leak path summary from q2tool .pts (first -> last point)
        $leakPts = ""
        if ($class -eq "leak") {
            $ptsFile = Get-ChildItem (Join-Path $Runner "leakcheck_build\maps\*.pts") -ErrorAction SilentlyContinue |
                Sort-Object Length -Descending | Select-Object -First 1
            if ($ptsFile) {
                $pts = Get-Content $ptsFile.FullName | Where-Object { $_ -match '^-?[\d.]+\s' }
                if ($pts.Count -ge 2) { $leakPts = "$($pts[0].Trim()) -> $($pts[-1].Trim()) ($($pts.Count) pts)" }
                elseif ($pts.Count -eq 1) { $leakPts = $pts[0].Trim() }
            }
        }

        # preserve failing artifacts for diagnosis
        if ($class -ne "ok") {
            $fd = if ($FailDir) { $FailDir } else { Join-Path $PSScriptRoot "sweep-failures" }
            New-Item -ItemType Directory -Force $fd | Out-Null
            Copy-Item $logsPath (Join-Path $fd "$seed.log") -Force -ErrorAction SilentlyContinue
            Copy-Item (Join-Path $Runner "leakcheck.status.txt") (Join-Path $fd "$seed.status.txt") -Force -ErrorAction SilentlyContinue
            if ($mapFile) { Copy-Item $mapFile.FullName (Join-Path $fd "$seed.map") -Force }
            $ptsAll = Get-ChildItem (Join-Path $Runner "leakcheck_build\maps\*.pts") -ErrorAction SilentlyContinue
            foreach ($pf in $ptsAll) { Copy-Item $pf.FullName (Join-Path $fd "$seed_$($pf.Name)") -Force }
        }

        $results += [pscustomobject]@{
            Seed = $seed; Phase = $phase; Errors = $errors; Class = $class
            Rerolls = $rerolls; Elapsed = $elapsed; Metrics = $metrics; LeakPts = $leakPts
        }
        Write-Host ("{0,-14} {1,-8} errors={2,-3} class={3,-10} rerolls={4} {5} {6}" -f
            $seed, $phase, $errors, $class, $rerolls, $metrics, $leakPts)
    }
}
finally {
    [System.IO.File]::WriteAllBytes($obsidianLua, $origBytes)
}

if ($Determinism -and $Seeds.Count -gt 0) {
    Write-Host ""
    Write-Host "determinism check: rerunning $($Seeds[0]) ..."
    $seed = $Seeds[0]
    $script = $latin1.GetString($origBytes)
    $lines = @($script -split "`r?`n")
    while ($lines.Count -gt 0) {
        $last = $lines[-1].Trim()
        if ($last -match '^function ob_get_(random_words|password)\(\) return ' -or $last -eq "") {
            $lines = $lines[0..($lines.Count - 2)]
        } else { break }
    }
    $script = $lines -join "`r`n"
    $script += "`r`nfunction ob_get_random_words() return '$seed' end`r`n"
    $script += "function ob_get_password() return '$seed' end`r`n"
    [System.IO.File]::WriteAllBytes($obsidianLua, $latin1.GetBytes($script))
    Remove-Item (Join-Path $Runner "leakcheck.status.txt") -ErrorAction SilentlyContinue
    $proc = Start-Process $exe -WorkingDirectory $Runner `
        -ArgumentList '-b','leakcheck.pak','-v' `
        -RedirectStandardOutput (Join-Path $Runner "sweep-out.log") `
        -RedirectStandardError (Join-Path $Runner "sweep-err.log") -PassThru
    if (-not $proc.WaitForExit(300000)) { $proc.Kill(); $proc.WaitForExit() }
    $mapFile2 = Get-ChildItem (Join-Path $Runner "leakcheck_build\maps\*.map") -ErrorAction SilentlyContinue |
        Sort-Object Length -Descending | Select-Object -First 1
    $hash2 = ""
    if ($mapFile2) {
        $sorted2 = (Get-Content $mapFile2.FullName) | Sort-Object
        $bytes2 = [System.Text.Encoding]::UTF8.GetBytes($sorted2 -join "`n")
        $sha2 = [System.Security.Cryptography.SHA256]::Create()
        $hash2 = ([System.BitConverter]::ToString($sha2.ComputeHash($bytes2)) -replace '-','').Substring(0, 12)
    }
    if ($hash2 -eq $script:firstHash -and $hash2 -ne "") {
        Write-Host "determinism: OK ($hash2)"
    } else {
        Write-Host "determinism: MISMATCH (first=$($script:firstHash) rerun=$hash2)"
    }
    [System.IO.File]::WriteAllBytes($obsidianLua, $origBytes)
}

$passed = @($results | Where-Object { $_.Class -eq "ok" }).Count
Write-Host ""
Write-Host ("pass {0}/{1} ({2:P0})" -f $passed, $results.Count, ($passed / [math]::Max(1,$results.Count)))
$results | Group-Object Class | Sort-Object Count -Descending |
    ForEach-Object { Write-Host ("  {0,-10} {1}" -f $_.Name, $_.Count) }

if ($OutFile) {
    $results | Export-Csv -Path $OutFile -NoTypeInformation
    Write-Host "wrote $OutFile"
}
