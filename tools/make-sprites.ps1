param(
    [string]$AddonDir = "$PSScriptRoot\..\TimbermawTracker",
    [string]$PreviewOut = "$PSScriptRoot\sprites-preview.png"
)
# Saves the TimbermawTracker virtual kill sprites as 32-bit TGA files for WoW (light grey, tinted
# in game), plus a PNG preview: a trail of paw prints and a few Felwood-tinted leaves, the smoke puff.
#   Paw.tga   32x32  one paw print, toes pointing up (rotated in game to the running direction)
#   Leaf.tga  32x32  one falling leaf for the Felwood theme, drawn diagonally
#   Feather.tga, Bead.tga 32x32  catch burst bits (shop cosmetics), tinted in game
#   Smoke.tga 128x128 one soft smoke puff (overlapping blurred blobs, no hard edge), tinted dark
#             in game for the shadow the giant furbolg rises from

. "$PSScriptRoot\Draw.ps1"
. "$PSScriptRoot\Tga.ps1"

$paw, $g = NewCanvas 32 32
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 225, 225, 225))
# Pad: a wide rounded shape in the lower half.
$g.FillEllipse($brush, 8, 15, 16, 13)
# Four toes on an arc above the pad, the middle two higher.
$g.FillEllipse($brush, 3, 10, 6, 8)
$g.FillEllipse($brush, 9, 4, 6, 8)
$g.FillEllipse($brush, 17, 4, 6, 8)
$g.FillEllipse($brush, 23, 10, 6, 8)
$g.Dispose()
SaveTga $paw "$AddonDir\Paw.tga"

# Leaf: the laurel leaf shape from the bottom left corner to the top right one, with a short stem.
$leaf, $g = NewCanvas 32 32
$g.DrawLine((New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 150, 150, 150), 1.5)), 2, 30, 6, 26)
Leaf $g 5 27 -45 31
$g.Dispose()
SaveTga $leaf "$AddonDir\Leaf.tga"

# Feather (catch burst, shop cosmetic): a long narrow vane on the diagonal, its quill a darker line
# running through it and out at the bottom left, two notches cut in the vane.
$feather, $g = NewCanvas 32 32
$g.TranslateTransform(16, 16)
$g.RotateTransform(-45)
$g.FillEllipse($brush, -11, -4.5, 25, 9)
$clear = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Transparent)
$g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
$g.FillPolygon($clear, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(-2, -5)), (New-Object System.Drawing.PointF(2, -5)), (New-Object System.Drawing.PointF(-1, -1.5))))
$g.FillPolygon($clear, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(4, 5)), (New-Object System.Drawing.PointF(8, 5)), (New-Object System.Drawing.PointF(5, 1.5))))
$g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
$g.DrawLine((New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 150, 150, 150), 1.2)), -15, 0, 13, 0)
$g.ResetTransform()
$g.Dispose()
SaveTga $feather "$AddonDir\Feather.tga"

# Bead (catch burst, shop cosmetic): a round bead with a soft shading and a bright highlight.
$bead, $g = NewCanvas 32 32
$round = New-Object System.Drawing.Drawing2D.GraphicsPath
$round.AddEllipse(4, 4, 24, 24)
$g.SetClip($round)
$g.FillEllipse($brush, 4, 4, 24, 24)
$g.FillEllipse((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 170, 170, 170))), 9, 11, 20, 18)
$g.FillEllipse($brush, 6, 6, 18, 18)
$g.FillEllipse((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 255, 255))), 10, 9, 7, 6)
$g.Dispose()
SaveTga $bead "$AddonDir\Bead.tga"

# Smoke: a few gaussian blobs summed into a density, alpha = 1 - exp(-density), times a radial
# window that reaches 0 well inside the border, so the puff never shows a square edge.
$smoke = New-Object System.Drawing.Bitmap(128, 128, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
# x, y, radius, weight (texture pixels)
$blobs = @(
    @(64, 64, 30, 1.6), @(46, 56, 20, 0.9), @(82, 54, 22, 0.9), @(56, 80, 20, 0.8),
    @(78, 78, 18, 0.8), @(64, 42, 16, 0.6), @(38, 74, 14, 0.5), @(90, 70, 14, 0.5)
)
for ($y = 0; $y -lt 128; $y++) {
    for ($x = 0; $x -lt 128; $x++) {
        $density = 0.0
        foreach ($b in $blobs) {
            $dx = $x - $b[0]; $dy = $y - $b[1]
            $density += $b[3] * [Math]::Exp(-($dx * $dx + $dy * $dy) / (2 * $b[2] * $b[2]))
        }
        $r = [Math]::Sqrt(($x - 63.5) * ($x - 63.5) + ($y - 63.5) * ($y - 63.5)) / 60
        $window = if ($r -ge 1) { 0 } else { [Math]::Pow(1 - $r * $r, 2) }
        $a = [int][Math]::Round(255 * (1 - [Math]::Exp(-$density)) * $window)
        $smoke.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, 235, 235, 235))
    }
}
SaveTga $smoke "$AddonDir\Smoke.tga"

# Preview at 3x scale on a dark background: six paw prints walking to the right, alternating
# feet, brown tint; then three leaves with the Felwood tints.
function Tint([double]$r, [double]$gr, [double]$b) {
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix00 = $r; $cm.Matrix11 = $gr; $cm.Matrix22 = $b; $cm.Matrix33 = 1; $cm.Matrix44 = 1
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    return $ia
}
$pv = New-Object System.Drawing.Bitmap(560, 330)
$pg = [System.Drawing.Graphics]::FromImage($pv)
$pg.Clear([System.Drawing.Color]::FromArgb(255, 30, 30, 30))
$px = [System.Drawing.GraphicsUnit]::Pixel
$right = $paw.Clone()
$right.RotateFlip([System.Drawing.RotateFlipType]::Rotate90FlipNone)
$brown = Tint 0.55 0.4 0.25
for ($i = 0; $i -lt 6; $i++) {
    $y = if ($i % 2 -eq 0) { 18 } else { 54 }
    $pg.DrawImage($right, (New-Object System.Drawing.Rectangle((10 + 66 * $i), $y, 48, 48)), 0, 0, 32, 32, $px, $brown)
}
$tints = @((Tint 0.45 0.8 0.1), (Tint 0.65 0.75 0.15), (Tint 0.55 0.4 0.12))
for ($i = 0; $i -lt 3; $i++) {
    $pg.DrawImage($leaf, (New-Object System.Drawing.Rectangle((40 + 130 * $i), 120, 96, 96)), 0, 0, 32, 32, $px, $tints[$i])
}
# The smoke puff, untinted, at its own size.
$pg.DrawImage($smoke, (New-Object System.Drawing.Rectangle(424, 51, 128, 128)), 0, 0, 128, 128, $px)
# Bottom row: the feathers and the beads with the burst tints, at 3x.
$featherTints = @((Tint 0.95 0.93 0.85), (Tint 0.75 0.22 0.12), (Tint 0.25 0.22 0.2))
$beadTints = @((Tint 0.35 0.6 1), (Tint 0.4 0.95 0.85), (Tint 0.85 0.95 1))
for ($i = 0; $i -lt 3; $i++) {
    $pg.DrawImage($feather, (New-Object System.Drawing.Rectangle((10 + 90 * $i), 230, 96, 96)), 0, 0, 32, 32, $px, $featherTints[$i])
    $pg.DrawImage($bead, (New-Object System.Drawing.Rectangle((290 + 90 * $i), 230, 96, 96)), 0, 0, 32, 32, $px, $beadTints[$i])
}
$pg.Dispose()
$pv.Save($PreviewOut, [System.Drawing.Imaging.ImageFormat]::Png)
"ok"
