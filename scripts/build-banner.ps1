<#
  build-banner.ps1
  Genera assets/banner-dark.svg y assets/banner-light.svg (1200x320).

  - Si existe assets/avatar.jpg: corrige la orientacion EXIF, recorta un cuadrado,
    lo reduce a 300x300 (2x para pantallas retina) y lo incrusta en base64 dentro del
    banner, recortado en circulo de 150 px con borde de 2 px en el color acento.
  - Si no existe: deja un placeholder circular con iniciales (bloque comentado en el SVG).

  Por que incrustar: GitHub elimina el atributo style (border-radius) del HTML del README
  y un SVG mostrado como <img> no puede cargar archivos externos. Incrustar la foto es la
  unica forma de integrarla en el hero sin depender de JavaScript.

  Uso (desde la raiz del repo, Windows PowerShell 5.1+):
    powershell -ExecutionPolicy Bypass -File scripts/build-banner.ps1
    powershell -ExecutionPolicy Bypass -File scripts/build-banner.ps1 -FocusY 0.25

  -FocusY: punto vertical del recorte (0 = arriba, 0.5 = centro). Para retratos, 0.2-0.35.
#>
param(
  [string]$Avatar = 'assets/avatar.jpg',
  [double]$FocusY = 0.42,
  [ValidateSet('en','es')]
  [string]$Lang = 'en'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$avatarPath = if ([System.IO.Path]::IsPathRooted($Avatar)) { $Avatar } else { Join-Path $root $Avatar }
$assetsDir = Join-Path $root 'assets'

function Get-AvatarDataUri([string]$path, [double]$focusY) {
  Add-Type -AssemblyName System.Drawing
  $src = [System.Drawing.Image]::FromFile($path)
  try {
    if ($src.PropertyIdList -contains 0x0112) {
      switch ([int]$src.GetPropertyItem(0x0112).Value[0]) {
        3 { $src.RotateFlip([System.Drawing.RotateFlipType]::Rotate180FlipNone) }
        6 { $src.RotateFlip([System.Drawing.RotateFlipType]::Rotate90FlipNone) }
        8 { $src.RotateFlip([System.Drawing.RotateFlipType]::Rotate270FlipNone) }
      }
    }
    $side = [Math]::Min($src.Width, $src.Height)
    $x = [int](($src.Width - $side) / 2)
    $y = [int](($src.Height - $side) * [Math]::Max(0, [Math]::Min(1, $focusY)))
    $dst = New-Object System.Drawing.Bitmap 300, 300
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $destRect = New-Object System.Drawing.Rectangle 0, 0, 300, 300
    $srcRect = New-Object System.Drawing.Rectangle $x, $y, $side, $side
    $g.DrawImage($src, $destRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $params = New-Object System.Drawing.Imaging.EncoderParameters 1
    $params.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 86L
    $ms = New-Object System.IO.MemoryStream
    $dst.Save($ms, $codec, $params)
    $dst.Dispose()
    Write-Host ("Avatar incrustado: 300x300 JPEG, {0:N0} KB" -f ($ms.Length / 1KB))
    return 'data:image/jpeg;base64,' + [Convert]::ToBase64String($ms.ToArray())
  }
  finally { $src.Dispose() }
}

# Tokens de color por tema (ver docs de paleta)
$themes = @{
  dark  = @{ bg = '#0D1117'; border = '#30363D'; text = '#E6EDF3'; muted = '#8B949E'; accent = '#38BDF8'; dot = '#30363D'; surface = '#161B22' }
  light = @{ bg = '#FFFFFF'; border = '#D0D7DE'; text = '#1F2328'; muted = '#59636E'; accent = '#0284C7'; dot = '#D0D7DE'; surface = '#F6F8FA' }
}

$mono = "'JetBrains Mono', 'SFMono-Regular', Consolas, 'Liberation Mono', Menlo, monospace"
$sans = "-apple-system, BlinkMacSystemFont, 'Segoe UI', 'Noto Sans', Helvetica, Arial, sans-serif"

$avatarUri = $null
if (Test-Path $avatarPath) { $avatarUri = Get-AvatarDataUri $avatarPath $FocusY }
else { Write-Host "No se encontro $Avatar - se genera el banner con placeholder." }

$copy = if ($Lang -eq 'es') {
  @{
    title  = "Julian Esteban Ballesteros Ortiz &#8212; Desarrollador de Software Junior (Spring Boot + Angular + IA). Ubat&#233;, Colombia. En etapa final de Ingenier&#237;a de Sistemas."
    role   = "Desarrollador de Software Junior &#183; Spring Boot + Angular &#183; Integraci&#243;n de IA"
    status = "Pr&#243;ximo a graduarme &#8212; abierto a mi primer rol en software e IA"
    suffix = "-es"
  }
} else {
  @{
    title  = "Julian Esteban Ballesteros Ortiz &#8212; Junior Software Developer (Spring Boot + Angular + AI Integration). Ubat&#233;, Colombia. Graduating soon, open to entry-level software and AI roles."
    role   = "Junior Software Developer &#183; Spring Boot + Angular &#183; AI Integration"
    status = "Graduating soon &#8212; open to my first Junior Software &amp; AI role"
    suffix = ""
  }
}

foreach ($name in $themes.Keys) {
  $t = $themes[$name]

  if ($avatarUri) {
    $avatarBlock = @"
  <!-- AVATAR: assets/avatar.jpg incrustada (150x150, circulo, borde 2px acento) -->
  <image href="$avatarUri" x="965" y="85" width="150" height="150" preserveAspectRatio="xMidYMid slice" clip-path="url(#avatar-clip)"/>
"@
  }
  else {
    $avatarBlock = @"
  <!-- AVATAR PLACEHOLDER: sube assets/avatar.jpg y ejecuta scripts/build-banner.ps1
  <image href="data:image/jpeg;base64,..." x="965" y="85" width="150" height="150" preserveAspectRatio="xMidYMid slice" clip-path="url(#avatar-clip)"/>
  -->
  <circle cx="1040" cy="160" r="75" fill="$($t.surface)"/>
  <text x="1040" y="174" text-anchor="middle" font-family="$mono" font-size="40" font-weight="600" fill="$($t.muted)">JB</text>
"@
  }

  $svg = @"
<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="320" viewBox="0 0 1200 320" role="img" aria-labelledby="title">
  <title id="title">$($copy.title)</title>
  <defs>
    <pattern id="dots" width="24" height="24" patternUnits="userSpaceOnUse">
      <circle cx="2" cy="2" r="1.2" fill="$($t.dot)"/>
    </pattern>
    <linearGradient id="fade" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="1"/>
    </linearGradient>
    <mask id="fade-mask"><rect x="600" y="0" width="600" height="320" fill="url(#fade)"/></mask>
    <clipPath id="card"><rect width="1200" height="320" rx="12"/></clipPath>
    <clipPath id="avatar-clip"><circle cx="1040" cy="160" r="75"/></clipPath>
  </defs>

  <g clip-path="url(#card)">
    <rect width="1200" height="320" fill="$($t.bg)"/>
    <rect x="600" y="0" width="600" height="320" fill="url(#dots)" mask="url(#fade-mask)"/>
  </g>
  <rect x="0.5" y="0.5" width="1199" height="319" rx="12" fill="none" stroke="$($t.border)"/>

  <!-- Texto -->
  <text x="72" y="92" font-family="$mono" font-size="15" letter-spacing="1.5" fill="$($t.muted)">github.com/Truder3105</text>
  <text x="72" y="148" font-family="$mono" font-size="40" font-weight="700" letter-spacing="-0.5" fill="$($t.text)">Julian Esteban Ballesteros Ortiz</text>
  <text x="72" y="192" font-family="$sans" font-size="21" fill="$($t.text)">$($copy.role)</text>
  <line x1="72" y1="226" x2="880" y2="226" stroke="$($t.border)" stroke-width="1"/>
  <text x="72" y="262" font-family="$sans" font-size="16" fill="$($t.muted)">Ubat&#233;, Cundinamarca, Colombia</text>
  <circle cx="336" cy="256.5" r="4" fill="$($t.accent)"/>
  <text x="350" y="262" font-family="$sans" font-size="16" fill="$($t.text)">$($copy.status)</text>

$avatarBlock
  <circle cx="1040" cy="160" r="76" fill="none" stroke="$($t.accent)" stroke-width="2"/>
</svg>
"@

  $fileName = "banner-$name$($copy.suffix).svg"
  $out = Join-Path $assetsDir $fileName
  [System.IO.File]::WriteAllText($out, $svg, (New-Object System.Text.UTF8Encoding $false))
  Write-Host ("Generado: assets/{0} ({1:N0} KB)" -f $fileName, ((Get-Item $out).Length / 1KB))
}
