Add-Type -AssemblyName System.Drawing

# Genera un tileset simple de mazmorra de 512x512 (16x16 tiles de 32x32).
# Ejecutar con: powershell -ExecutionPolicy Bypass -File tools/make_dungeon_tileset.ps1
$out = Join-Path $PSScriptRoot '..\assets\world\Dungeon_Tileset_32x32.png'
$out = [System.IO.Path]::GetFullPath($out)

$bmp = New-Object System.Drawing.Bitmap(512, 512)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half

$rng = New-Object System.Random(1337)

function Adjust([System.Drawing.Color] $c, [int] $d) {
    $r = [Math]::Max(0, [Math]::Min(255, [int]$c.R + $d))
    $g2 = [Math]::Max(0, [Math]::Min(255, [int]$c.G + $d))
    $b = [Math]::Max(0, [Math]::Min(255, [int]$c.B + $d))
    return [System.Drawing.Color]::FromArgb($r, $g2, $b)
}

function TileOrigin([int] $id) {
    $tx = [int](($id % 16) * 32)
    $ty = [int]([Math]::Floor($id / 16.0) * 32)
    return @($tx, $ty)
}

function Draw-Floor([int] $id, [System.Drawing.Color] $base, [int] $variant) {
    $o = TileOrigin $id
    $ox = $o[0]; $oy = $o[1]
    $g.FillRectangle((New-Object System.Drawing.SolidBrush($base)), $ox, $oy, 32, 32)

    # Cuatro losetas interiores para dar textura de piedra.
    for ($by = 0; $by -lt 2; $by++) {
        for ($bx = 0; $bx -lt 2; $bx++) {
            $d = (($bx + $by + $variant) % 3) * 5 - 5
            $brush = New-Object System.Drawing.SolidBrush((Adjust $base $d))
            $g.FillRectangle($brush, $ox + $bx * 16 + 1, $oy + $by * 16 + 1, 14, 14)
            $brush.Dispose()
        }
    }

    # Juntas oscuras.
    $dark = New-Object System.Drawing.SolidBrush((Adjust $base -22))
    $g.FillRectangle($dark, $ox + 15, $oy, 2, 32)
    $g.FillRectangle($dark, $ox, $oy + 15, 32, 2)
    $dark.Dispose()

    if ($variant -eq 2) {
        $pen = New-Object System.Drawing.Pen((Adjust $base -35), 2)
        $g.DrawLine($pen, $ox + 4, $oy + 6, $ox + 13, $oy + 14)
        $g.DrawLine($pen, $ox + 13, $oy + 14, $ox + 10, $oy + 24)
        $g.DrawLine($pen, $ox + 10, $oy + 24, $ox + 22, $oy + 29)
        $pen.Dispose()
    }
    if ($variant -eq 3) {
        $moss = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(90, 70, 110, 70))
        $g.FillEllipse($moss, $ox + 4, $oy + 20, 9, 6)
        $g.FillEllipse($moss, $ox + 20, $oy + 5, 7, 5)
        $moss.Dispose()
    }

    # Motas aleatorias.
    for ($i = 0; $i -lt 34; $i++) {
        $px = $ox + $rng.Next(1, 31)
        $py = $oy + $rng.Next(1, 31)
        $c = Adjust $base ($rng.Next(-12, 14))
        $bmp.SetPixel($px, $py, $c)
    }
}

function Draw-Wall([int] $id, [System.Drawing.Color] $base, [bool] $topEdge, [bool] $leftEdge) {
    $o = TileOrigin $id
    $ox = $o[0]; $oy = $o[1]
    $g.FillRectangle((New-Object System.Drawing.SolidBrush($base)), $ox, $oy, 32, 32)

    # Ladrillos.
    for ($row = 0; $row -lt 3; $row++) {
        $yy = $oy + $row * 11
        $offset = if ($row % 2 -eq 0) { 0 } else { -8 }
        for ($bx = -1; $bx -lt 3; $bx++) {
            $xx = $ox + $bx * 16 + $offset
            $d = $rng.Next(-6, 7)
            $brush = New-Object System.Drawing.SolidBrush((Adjust $base $d))
            $g.FillRectangle($brush, $xx + 1, $yy + 1, 14, 9)
            $brush.Dispose()
        }
    }

    if ($topEdge) {
        $pen = New-Object System.Drawing.Pen((Adjust $base 26), 3)
        $g.DrawLine($pen, $ox + 1, $oy + 2, $ox + 31, $oy + 2)
        $pen.Dispose()
    }
    if ($leftEdge) {
        $pen = New-Object System.Drawing.Pen((Adjust $base 20), 2)
        $g.DrawLine($pen, $ox + 2, $oy + 2, $ox + 2, $oy + 30)
        $pen.Dispose()
    }
}

Draw-Floor 0 ([System.Drawing.Color]::FromArgb(58, 63, 74)) 0
Draw-Floor 1 ([System.Drawing.Color]::FromArgb(67, 73, 86)) 1
Draw-Floor 2 ([System.Drawing.Color]::FromArgb(53, 58, 68)) 2
Draw-Floor 3 ([System.Drawing.Color]::FromArgb(60, 68, 71)) 3
Draw-Wall 16 ([System.Drawing.Color]::FromArgb(34, 38, 46)) $false $false
Draw-Wall 17 ([System.Drawing.Color]::FromArgb(39, 44, 53)) $false $false
Draw-Wall 18 ([System.Drawing.Color]::FromArgb(44, 50, 60)) $true $false
Draw-Wall 19 ([System.Drawing.Color]::FromArgb(48, 54, 64)) $true $true

# Antorcha sobre suelo.
$o = TileOrigin 32
$floorBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(58, 63, 74))
$g.FillRectangle($floorBrush, $o[0], $o[1], 32, 32)
$floorBrush.Dispose()
$handle = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(92, 62, 38))
$g.FillRectangle($handle, $o[0] + 14, $o[1] + 18, 4, 11)
$handle.Dispose()
$flame = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(240, 130, 40))
$g.FillEllipse($flame, $o[0] + 11, $o[1] + 7, 10, 13)
$flame.Dispose()
$core = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 225, 120))
$g.FillEllipse($core, $o[0] + 14, $o[1] + 10, 5, 8)
$core.Dispose()

# Escombros sobre suelo.
$o = TileOrigin 33
$floorBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(58, 63, 74))
$g.FillRectangle($floorBrush, $o[0], $o[1], 32, 32)
$floorBrush.Dispose()
$stone = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(86, 92, 104))
$g.FillEllipse($stone, $o[0] + 5, $o[1] + 18, 10, 7)
$g.FillEllipse($stone, $o[0] + 17, $o[1] + 12, 8, 6)
$g.FillEllipse($stone, $o[0] + 11, $o[1] + 7, 6, 5)
$stone.Dispose()

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Tileset generado: $out"
