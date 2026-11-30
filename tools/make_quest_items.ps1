Add-Type -AssemblyName System.Drawing

$outDir = Join-Path (Get-Location) 'assets\quest'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

function New-PixelArt([string]$name, [scriptblock]$draw) {
    $bmp = New-Object System.Drawing.Bitmap(32, 32)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $g.Clear([System.Drawing.Color]::Transparent)
    & $draw $g
    $g.Dispose()
    $path = Join-Path $outDir $name
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

function Rect($g, $color, $x, $y, $w, $h) {
    $brush = New-Object System.Drawing.SolidBrush($color)
    $g.FillRectangle($brush, $x, $y, $w, $h)
    $brush.Dispose()
}

# Restos de un aventurero: manto oscuro, botas y cráneo pálido.
New-PixelArt 'cadaver.png' {
    param($g)
    Rect $g ([System.Drawing.Color]::FromArgb(35, 30, 42)) 3 18 22 8
    Rect $g ([System.Drawing.Color]::FromArgb(52, 45, 62)) 5 15 17 8
    Rect $g ([System.Drawing.Color]::FromArgb(25, 22, 30)) 4 25 7 3
    Rect $g ([System.Drawing.Color]::FromArgb(25, 22, 30)) 17 25 7 3
    Rect $g ([System.Drawing.Color]::FromArgb(120, 48, 48)) 8 17 13 3
    Rect $g ([System.Drawing.Color]::FromArgb(214, 202, 170)) 20 11 9 9
    Rect $g ([System.Drawing.Color]::FromArgb(238, 228, 196)) 21 12 7 7
    Rect $g ([System.Drawing.Color]::FromArgb(40, 35, 35)) 23 14 2 2
    Rect $g ([System.Drawing.Color]::FromArgb(40, 35, 35)) 27 14 2 2
    Rect $g ([System.Drawing.Color]::FromArgb(160, 145, 120)) 24 18 4 1
}

# Cofre antiguo: madera, cinchos dorados y cerradura.
New-PixelArt 'coffer.png' {
    param($g)
    Rect $g ([System.Drawing.Color]::FromArgb(54, 34, 22)) 4 10 24 18
    Rect $g ([System.Drawing.Color]::FromArgb(92, 58, 34)) 5 11 22 16
    Rect $g ([System.Drawing.Color]::FromArgb(123, 79, 45)) 5 11 22 5
    Rect $g ([System.Drawing.Color]::FromArgb(54, 34, 22)) 4 18 24 3
    Rect $g ([System.Drawing.Color]::FromArgb(220, 176, 72)) 8 10 3 18
    Rect $g ([System.Drawing.Color]::FromArgb(220, 176, 72)) 21 10 3 18
    Rect $g ([System.Drawing.Color]::FromArgb(220, 176, 72)) 4 16 24 3
    Rect $g ([System.Drawing.Color]::FromArgb(255, 222, 110)) 14 16 5 5
    Rect $g ([System.Drawing.Color]::FromArgb(70, 50, 20)) 16 18 2 2
}

Write-Output 'Texturas de mision creadas: cadaver.png, coffer.png'
