# Draws the boxed social icons used in the signature (48x48 PNGs, shown at 24x24 for sharp retina display).
# Run once: powershell -ExecutionPolicy Bypass -File .\Make-Icons.ps1
# The assets folder (logo + icons) must be hosted publicly; put its URL in signature-config.json (AssetBaseUrl).

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$outDir = Join-Path $PSScriptRoot 'assets'
New-Item -ItemType Directory -Force $outDir | Out-Null

$S = 48          # canvas size (2x of display size)
$border = 2      # 1px at display size

function New-Canvas([string]$hex) {
    $bmp = New-Object System.Drawing.Bitmap $S, $S
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([System.Drawing.Color]::White)
    $color = [System.Drawing.ColorTranslator]::FromHtml($hex)
    $pen = New-Object System.Drawing.Pen $color, $border
    $g.DrawRectangle($pen, $border / 2, $border / 2, $S - $border, $S - $border)
    return @{ Bmp = $bmp; G = $g; Color = $color }
}

function Save-Canvas($c, [string]$name) {
    $path = Join-Path $outDir "$name.png"
    $c.G.Dispose()
    $c.Bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $c.Bmp.Dispose()
    Write-Host "wrote $path"
}

function Draw-CenteredText($c, [string]$text, [float]$size, [float]$dy = 0) {
    $font = New-Object System.Drawing.Font 'Arial', $size, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    $brush = New-Object System.Drawing.SolidBrush $c.Color
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
    $rect = New-Object System.Drawing.RectangleF 0, $dy, $S, $S
    $c.G.DrawString($text, $font, $brush, $rect, $fmt)
}

# Facebook: "f"
$c = New-Canvas '#1877F2'
Draw-CenteredText $c 'f' 28 2
Save-Canvas $c 'facebook'

# LinkedIn: "in"
$c = New-Canvas '#0A66C2'
Draw-CenteredText $c 'in' 20 1
Save-Canvas $c 'linkedin'

# Instagram: rounded square, lens, flash dot
$c = New-Canvas '#E4405F'
$pen = New-Object System.Drawing.Pen $c.Color, 3
$r = 7; $x = 13; $y = 13; $w = 22; $h = 22
$path = New-Object System.Drawing.Drawing2D.GraphicsPath
$path.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90)
$path.AddArc($x + $w - 2 * $r, $y, 2 * $r, 2 * $r, 270, 90)
$path.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90)
$path.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90)
$path.CloseFigure()
$c.G.DrawPath($pen, $path)
$c.G.DrawEllipse($pen, 18.5, 18.5, 11, 11)
$c.G.FillEllipse((New-Object System.Drawing.SolidBrush $c.Color), 29, 16, 3.4, 3.4)
Save-Canvas $c 'instagram'

# X: one heavy stroke, one light stroke
$c = New-Canvas '#000000'
$heavy = New-Object System.Drawing.Pen $c.Color, 4.5
$light = New-Object System.Drawing.Pen $c.Color, 2.5
$c.G.DrawLine($heavy, 15, 14, 33, 34)
$c.G.DrawLine($light, 33, 14, 15, 34)
Save-Canvas $c 'x'

# Website: globe in the club's brand blue
$c = New-Canvas '#1c3f95'
$pen = New-Object System.Drawing.Pen $c.Color, 2.5
$c.G.DrawEllipse($pen, 13, 13, 22, 22)                    # outline
$c.G.DrawEllipse($pen, 19, 13, 10, 22)                    # meridian
$c.G.DrawLine($pen, 13, 24, 35, 24)                       # equator
$c.G.DrawLine($pen, 15.5, 18, 32.5, 18)                   # upper latitude
$c.G.DrawLine($pen, 15.5, 30, 32.5, 30)                   # lower latitude
Save-Canvas $c 'website'

# TikTok: music-note style mark
$c = New-Canvas '#000000'
$pen = New-Object System.Drawing.Pen $c.Color, 3.5
$pen.StartCap = 'Round'; $pen.EndCap = 'Round'
$c.G.DrawLine($pen, 25, 13, 25, 29)                       # stem
$c.G.DrawEllipse($pen, 15.5, 25, 9.5, 9.5)                # note head
$c.G.DrawBezier($pen, 25, 13, 26.5, 17.5, 29.5, 19.5, 33, 19.5)  # flag
Save-Canvas $c 'tiktok'

