param(
    [string]$Sheet = "$env:USERPROFILE\Downloads\PC _ Computer - Diablo 2 _ Diablo 2_ Lord of Destruction - Enemies & Bosses - Hell Bovine (Battle Axe).gif",
    [string]$Out = "$PSScriptRoot\..\TimbermawTracker\Secret\Bovine.tga",
    [string]$PreviewOut = "$PSScriptRoot\bovine-preview.png"
)
# Builds the TimbermawTracker secret reward's animated Hell Bovine (Diablo II) from a sprite sheet
# the user supplied: the 10 frames of the idle ("Neutral") animation facing the viewer, packed in
# a 256x256 TGA flipbook, 64x64 per frame, 4 frames per row, left to right then top to bottom.
# Third-party art: the output goes to TimbermawTracker\Secret, ignored by git and left out of
# releases. Also writes a PNG preview of the frames on a dark background.

. "$PSScriptRoot\Tga.ps1"

# Idle row facing the viewer, measured on the 4427x5307 sheet: frames every 141.2 pixels from
# x 2105, between y 2835 and 2980, on a flat grey (170, 170, 170) background.
$Frames = 10
$CellX = 2105; $CellPitch = 141.2; $CellW = 141
$CellY = 2835; $CellH = 145
$Bg = 170; $BgTolerance = 24
$BorderX = 2115  # the light frame line on the left of the "Neutral" block, inside the first cell
$Cell = 64; $PerRow = 4; $AtlasSize = 256  # not $Atlas: PowerShell names ignore case, $atlas is the bitmap

$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Sheet))
function IsBg($p, [int]$sheetX) { $sheetX -le $BorderX -or ([Math]::Abs($p.R - $Bg) + [Math]::Abs($p.G - $Bg) + [Math]::Abs($p.B - $Bg)) -le $BgTolerance }
function CellLeft([int]$i) { [int][Math]::Round($CellX + $i * $CellPitch) }

# One bounding box for all frames, relative to their cell, so the bovine does not jitter.
$minX = $CellW; $minY = $CellH; $maxX = 0; $maxY = 0
for ($i = 0; $i -lt $Frames; $i++) {
    $left = CellLeft $i
    for ($y = 0; $y -lt $CellH; $y++) {
        for ($x = 0; $x -lt $CellW; $x++) {
            if (-not (IsBg $src.GetPixel($left + $x, $CellY + $y) ($left + $x))) {
                if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
}
$boxW = $maxX - $minX + 1; $boxH = $maxY - $minY + 1
$scale = [Math]::Min($Cell / $boxW, $Cell / $boxH)
$drawW = [int]($boxW * $scale); $drawH = [int]($boxH * $scale)
"bounding box ${boxW}x${boxH} at ($minX, $minY), drawn ${drawW}x${drawH}"

$atlas = New-Object System.Drawing.Bitmap($AtlasSize, $AtlasSize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($atlas)
$g.Clear([System.Drawing.Color]::Transparent)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
for ($i = 0; $i -lt $Frames; $i++) {
    $left = CellLeft $i
    $frame = New-Object System.Drawing.Bitmap($boxW, $boxH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $boxH; $y++) {
        for ($x = 0; $x -lt $boxW; $x++) {
            $p = $src.GetPixel($left + $minX + $x, $CellY + $minY + $y)
            if (-not (IsBg $p ($left + $minX + $x))) { $frame.SetPixel($x, $y, $p) }
        }
    }
    # Centered horizontally, feet on the bottom of the cell.
    $cx = ($i % $PerRow) * $Cell + [int](($Cell - $drawW) / 2)
    $cy = [Math]::Floor($i / $PerRow) * $Cell + ($Cell - $drawH)
    $g.DrawImage($frame, (New-Object System.Drawing.Rectangle($cx, $cy, $drawW, $drawH)))
    $frame.Dispose()
}
$g.Dispose()
$src.Dispose()
New-Item -ItemType Directory -Path (Split-Path $Out) -Force | Out-Null
SaveTga $atlas $Out

$pv = New-Object System.Drawing.Bitmap(($AtlasSize * 2), ($AtlasSize * 2))
$pg = [System.Drawing.Graphics]::FromImage($pv)
$pg.Clear([System.Drawing.Color]::FromArgb(255, 20, 20, 30))
$pg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$pg.DrawImage($atlas, 0, 0, ($AtlasSize * 2), ($AtlasSize * 2))
$pg.Dispose()
$pv.Save($PreviewOut, [System.Drawing.Imaging.ImageFormat]::Png)
"ok"
