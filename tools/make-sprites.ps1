param(
    [string]$AddonDir = "$PSScriptRoot\..\TimbermawTracker",
    [string]$PreviewOut = "$PSScriptRoot\sprites-preview.png"
)
# Saves the TimbermawTracker virtual kill sprites as 32-bit TGA files for WoW (light grey, tinted
# in game), plus a PNG preview: a trail of paw prints and a few Felwood-tinted leaves.
#   Paw.tga   32x32  one paw print, toes pointing up (rotated in game to the running direction)
#   Leaf.tga  32x32  one falling leaf for the Felwood theme, drawn diagonally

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

# Preview at 3x scale on a dark background: six paw prints walking to the right, alternating
# feet, brown tint; then three leaves with the Felwood tints.
function Tint([double]$r, [double]$gr, [double]$b) {
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix00 = $r; $cm.Matrix11 = $gr; $cm.Matrix22 = $b; $cm.Matrix33 = 1; $cm.Matrix44 = 1
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    return $ia
}
$pv = New-Object System.Drawing.Bitmap(420, 230)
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
$pg.Dispose()
$pv.Save($PreviewOut, [System.Drawing.Imaging.ImageFormat]::Png)
"ok"
