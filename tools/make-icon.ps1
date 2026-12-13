# Draws the 1024x1024 app icon (no transparency, as Apple requires).
param([string]$Out = "$PSScriptRoot\..\Colouring\Assets.xcassets\AppIcon.appiconset\icon-1024.png")
Add-Type -AssemblyName System.Drawing

$size = 1024
$bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

# Background: soft sky gradient
$rect = New-Object System.Drawing.Rectangle(0, 0, $size, $size)
$bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, [System.Drawing.Color]::FromArgb(255, 255, 236, 179), [System.Drawing.Color]::FromArgb(255, 255, 183, 197), 45)
$g.FillRectangle($bg, $rect)

# Rainbow arc of thick strokes
$colors = @(
  [System.Drawing.Color]::FromArgb(255, 229, 57, 53),
  [System.Drawing.Color]::FromArgb(255, 251, 140, 0),
  [System.Drawing.Color]::FromArgb(255, 253, 216, 53),
  [System.Drawing.Color]::FromArgb(255, 67, 160, 71),
  [System.Drawing.Color]::FromArgb(255, 30, 136, 229),
  [System.Drawing.Color]::FromArgb(255, 142, 36, 170)
)
$w = 62
for ($i = 0; $i -lt $colors.Count; $i++) {
  $pen = New-Object System.Drawing.Pen($colors[$i], $w)
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $r = 380 - $i * $w
  $g.DrawArc($pen, 512 - $r, 640 - $r, 2 * $r, 2 * $r, 200, 140)
  $pen.Dispose()
}

# Sparkles: four-point stars
function Draw-Star($cx, $cy, $s) {
  $pts = @(
    (New-Object System.Drawing.PointF($cx, ($cy - $s))),
    (New-Object System.Drawing.PointF(($cx + $s * 0.22), ($cy - $s * 0.22))),
    (New-Object System.Drawing.PointF(($cx + $s), $cy)),
    (New-Object System.Drawing.PointF(($cx + $s * 0.22), ($cy + $s * 0.22))),
    (New-Object System.Drawing.PointF($cx, ($cy + $s))),
    (New-Object System.Drawing.PointF(($cx - $s * 0.22), ($cy + $s * 0.22))),
    (New-Object System.Drawing.PointF(($cx - $s), $cy)),
    (New-Object System.Drawing.PointF(($cx - $s * 0.22), ($cy - $s * 0.22)))
  )
  $g.FillPolygon([System.Drawing.Brushes]::White, $pts)
}
Draw-Star 250 230 70
Draw-Star 800 300 95
Draw-Star 700 140 45
Draw-Star 512 800 80
Draw-Star 230 760 50
Draw-Star 820 780 55

$g.Dispose()
$full = [System.IO.Path]::GetFullPath($Out)
$bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "Saved $full"
