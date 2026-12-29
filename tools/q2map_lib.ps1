# Helpers for writing 4TAK "Valve 220" .map files from PowerShell.

function New-TAK4Map {
  return @{ entities = [System.Collections.ArrayList]::new() }
}

function New-TAK4Entity([string]$classname, [hashtable]$keys = @{}) {
  $e = @{
    classname = $classname
    keys      = [ordered]@{}
    brushes   = [System.Collections.ArrayList]::new()
  }
  foreach ($k in $keys.Keys) { $e.keys[$k] = $keys[$k] }
  return $e
}

function Add-TAK4Entity($map, $entity) {
  [void]$map.entities.Add($entity)
}

function P([double[]]$p) { "( {0} {1} {2} )" -f $p[0], $p[1], $p[2] }

function Side([double[]]$a, [double[]]$b, [double[]]$c, [string]$tex, [string]$u, [string]$v) {
  "{0} {1} {2} {3} [ {4} ] [ {5} ] 0 1 1" -f (P $a), (P $b), (P $c), $tex, $u, $v
}

function Add-TAK4Box($entity, [double]$x1, [double]$y1, [double]$z1, [double]$x2, [double]$y2, [double]$z2, [string]$tex = 'e1u1/metal1_1', [string]$flags = '') {
  $wallU = '1 0 0 0'
  $wallV = '0 0 -1 0'
  $flatU = '1 0 0 0'
  $flatV = '0 -1 0 0'

  $sides = @(
    (Side @($x1, $y1, $z2) @($x1, $y2, $z2) @($x2, $y1, $z2) $tex $flatU $flatV),
    (Side @($x1, $y1, $z1) @($x2, $y1, $z1) @($x1, $y2, $z1) $tex $flatU $flatV),
    (Side @($x1, $y1, $z1) @($x1, $y1, $z2) @($x2, $y1, $z1) $tex $wallU $wallV),
    (Side @($x1, $y2, $z1) @($x2, $y2, $z1) @($x1, $y2, $z2) $tex $wallU $wallV),
    (Side @($x1, $y1, $z1) @($x1, $y2, $z1) @($x1, $y1, $z2) $tex '0 1 0 0' $wallV),
    (Side @($x2, $y1, $z1) @($x2, $y1, $z2) @($x2, $y2, $z1) $tex '0 1 0 0' $wallV)
  )

  if ($flags) {
    $sides = $sides | ForEach-Object { "$_ $flags" }
  }

  $brush = "// brush`n{`n" + ($sides -join "`n") + "`n}`n"
  [void]$entity.brushes.Add($brush)
}

# Emit a convex prism from an XY polygon given as flat pairs:
#   x0,y0, x1,y1, x2,y2, ...
# Orientation is detected automatically.
function Add-TAK4Prism($entity, $pts, [double]$z1, [double]$z2, [string]$tex = 'e1u1/metal1_1') {
  $n = [int]($pts.Count / 2)
  if ($n -lt 3) { return }

  $area = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $j = ($i + 1) % $n
    $ax = $pts[2 * $i]; $ay = $pts[2 * $i + 1]
    $bx = $pts[2 * $j]; $by = $pts[2 * $j + 1]
    $area += ($ax * $by - $bx * $ay)
  }
  if ([math]::Abs($area) -lt 1e-6) { return }

  $ccw = $area -gt 0
  $lines = @()

  for ($i = 0; $i -lt $n; $i++) {
    $j = ($i + 1) % $n
    $ax = $pts[2 * $i]; $ay = $pts[2 * $i + 1]
    $bx = $pts[2 * $j]; $by = $pts[2 * $j + 1]
    $dx = $bx - $ax; $dy = $by - $ay
    $len = [math]::Sqrt($dx * $dx + $dy * $dy)
    if ($len -lt 1e-6) { continue }

    if ($ccw) {
      $p0 = @($bx, $by, 0); $p1 = @($ax, $ay, 0)
    } else {
      $p0 = @($ax, $ay, 0); $p1 = @($bx, $by, 0)
    }
    $p2 = @($ax, $ay, 1)

    $lines += (Side $p0 $p1 $p2 $tex '1 0 0 0' '0 0 -1 0')
  }

  $tri = $null
  for ($i = 0; $i -lt $n -and -not $tri; $i++) {
    for ($j = $i + 1; $j -lt $n -and -not $tri; $j++) {
      for ($k = $j + 1; $k -lt $n -and -not $tri; $k++) {
        $ax = $pts[2 * $i]; $ay = $pts[2 * $i + 1]
        $bx = $pts[2 * $j]; $by = $pts[2 * $j + 1]
        $cx = $pts[2 * $k]; $cy = $pts[2 * $k + 1]
        $cross = ($bx - $ax) * ($cy - $ay) - ($by - $ay) * ($cx - $ax)
        if ([math]::Abs($cross) -gt 1e-6) { $tri = @($i, $j, $k) }
      }
    }
  }

  if ($tri) {
    $tx = @($pts[2 * $tri[0]], $pts[2 * $tri[0] + 1])
    $ty = @($pts[2 * $tri[1]], $pts[2 * $tri[1] + 1])
    $tz = @($pts[2 * $tri[2]], $pts[2 * $tri[2] + 1])

    $nz = ($ty[0] - $tx[0]) * ($tz[1] - $tx[1]) - ($ty[1] - $tx[1]) * ($tz[0] - $tx[0])

    if ($nz -gt 0) {
      $topOrder = @($tx, $tz, $ty); $botOrder = @($tx, $ty, $tz)
    } else {
      $topOrder = @($tx, $ty, $tz); $botOrder = @($tx, $tz, $ty)
    }

    $top = @()
    foreach ($q in $topOrder) { $top += @($q[0], $q[1], $z2) }
    $bot = @()
    foreach ($q in $botOrder) { $bot += @($q[0], $q[1], $z1) }

    $lines += (Side @($top[0..2]) @($top[3..5]) @($top[6..8]) $tex '1 0 0 0' '0 -1 0 0')
    $lines += (Side @($bot[0..2]) @($bot[3..5]) @($bot[6..8]) $tex '1 0 0 0' '0 -1 0 0')
  }

  $brush = "// brush`n{`n" + ($lines -join "`n") + "`n}`n"
  [void]$entity.brushes.Add($brush)
}

function Add-TAK4Point($map, [string]$classname, [double]$x, [double]$y, [double]$z, [hashtable]$keys = @{}) {
  $e = New-TAK4Entity $classname $keys
  $e.keys['origin'] = "$x $y $z"
  Add-TAK4Entity $map $e
}

function Save-TAK4Map($map, [string]$path) {
  $sb = [System.Text.StringBuilder]::new()

  foreach ($e in $map.entities) {
    [void]$sb.Append("{`n")
    [void]$sb.Append("`"classname`" `"$($e.classname)`"`n")

    foreach ($k in $e.keys.Keys) {
      [void]$sb.Append("`"$k`" `"$($e.keys[$k])`"`n")
    }

    foreach ($b in $e.brushes) { [void]$sb.Append($b) }

    [void]$sb.Append("}`n")
  }

  New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
  Set-Content -Path $path -Value $sb.ToString() -Encoding ascii
  Write-Output "wrote $path"
}
