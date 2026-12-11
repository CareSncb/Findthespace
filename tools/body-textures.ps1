# Shrinks the Universal Base Characters textures (CC0, Quaternius) for the game, with Windows' own
# System.Drawing: colour and normal maps to 1024 JPEG, roughness to 512 JPEG, hair and eyes to 512 PNG
# (hair keeps its transparency). Usage:
#   powershell -ExecutionPolicy Bypass -File tools/body-textures.ps1 -Src "<Base Characters/Godot - UE dir>" -Out prototypes/find-the-space/vendor/body
param([string]$Src, [string]$Out, [string]$Light)
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force $Out | Out-Null
$jpeg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
function Shrink([string]$name, [string]$to, [int]$size, [string]$fmt) {
  $img = [System.Drawing.Image]::FromFile((Join-Path $Src $name))
  $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $g.DrawImage($img, 0, 0, $size, $size)
  $path = Join-Path $Out $to
  if ($fmt -eq 'jpg') {
    $p = New-Object System.Drawing.Imaging.EncoderParameters 1
    $p.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 86L
    $bmp.Save($path, $jpeg, $p)
  } else { $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png) }
  $g.Dispose(); $bmp.Dispose(); $img.Dispose()
  "{0} {1}" -f $to, (Get-Item $path).Length
}
Shrink 'T_Superhero_Male_Dark.png' 'skin_dark.jpg' 1024 'jpg'
# The light skin lives in the pack's Textures folder: pass -Light <that folder> to add it
if ($Light) { $keep = $Src; $Src = $Light; Shrink 'T_Superhero_Male_Ligh.png' 'skin_light.jpg' 1024 'jpg'; $Src = $keep }
Shrink 'T_Superhero_Male_Normal.png' 'skin_normal.jpg' 1024 'jpg'
Shrink 'T_Superhero_Male_Roughness.png' 'skin_rough.jpg' 512 'jpg'
Shrink 'T_Hair_1_BaseColor.png' 'hair1.png' 512 'png'
Shrink 'T_Hair_2_BaseColor.png' 'hair2.png' 512 'png'
Shrink 'T_Eye_Brown.png' 'eye.png' 256 'png'
