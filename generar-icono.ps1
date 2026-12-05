# Genera PgControl.ico a partir de un diseno propio (cilindro de base de datos).
# Dibujo original con GDI+, sin assets de terceros: no hay problema de licencias.
#
# Ejecutar con:  powershell -ExecutionPolicy Bypass -File .\generar-icono.ps1

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$outDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$icoPath = Join-Path $outDir 'PgControl.ico'

$sizes = 16, 20, 24, 32, 48, 64, 128, 256

# Geometria base sobre un lienzo de 256x256
$L = 69.0    # borde izquierdo del cilindro
$W = 118.0   # ancho del cilindro
$EH = 36.0   # alto de la elipse
$TOP = 67.0  # techo
$BOTTOM = 184.0

function New-RoundedRectPath([single]$x, [single]$y, [single]$w, [single]$h, [single]$r) {
    $d = $r * 2
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function New-IconPngBytes([int]$Size) {
    $k = $Size / 256.0

    $bitmap = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.Clear([System.Drawing.Color]::Transparent)

    # Fondo: cuadrado redondeado con degradado
    $backgroundPath = New-RoundedRectPath 0 0 ([single]$Size) ([single]$Size) ([single](56 * $k))
    $backgroundBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.PointF(0, 0)),
        (New-Object System.Drawing.PointF(0, $Size)),
        [System.Drawing.Color]::FromArgb(255, 59, 130, 246),
        [System.Drawing.Color]::FromArgb(255, 29, 78, 216)
    )
    $graphics.FillPath($backgroundBrush, $backgroundPath)

    # Cuerpo del cilindro
    $left = [single]($L * $k)
    $width = [single]($W * $k)
    $ellipse = [single]($EH * $k)
    $top = [single]($TOP * $k)
    $bottom = [single]($BOTTOM * $k)
    $midTop = [single]($top + $ellipse / 2)
    $midBottom = [single]($bottom - $ellipse / 2)

    $body = New-Object System.Drawing.Drawing2D.GraphicsPath
    $body.AddArc($left, $top, $width, $ellipse, 180, 180)
    $body.AddLine($left + $width, $midTop, $left + $width, $midBottom)
    $body.AddArc($left, $bottom - $ellipse, $width, $ellipse, 0, 180)
    $body.CloseFigure()
    $graphics.FillPath((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)), $body)

    # Tapa superior (un tono mas claro para dar volumen)
    $lidBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 226, 236, 251))
    $graphics.FillEllipse($lidBrush, $left, $top, $width, $ellipse)

    # Lineas de separacion entre "discos" del cilindro
    if ($Size -ge 24) {
        $layerEllipse = [single]($ellipse * 0.88)
        $penWidth = [single][Math]::Max(1.0, 2.6 * $k)
        $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 47, 111, 224), $penWidth)
        foreach ($centerY in @(118.0, 144.0)) {
            $rectY = [single](($centerY * $k) - $layerEllipse / 2)
            $graphics.DrawArc($pen, $left, $rectY, $width, $layerEllipse, 0, 180)
        }
        $pen.Dispose()
    }

    $graphics.Dispose()
    $lidBrush.Dispose()
    $backgroundBrush.Dispose()
    $backgroundPath.Dispose()
    $body.Dispose()

    $stream = New-Object System.IO.MemoryStream
    $bitmap.Save($stream, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()

    return ,$stream.ToArray()
}

$entries = @()
foreach ($size in $sizes) {
    $entries += [PSCustomObject]@{
        Size  = $size
        Bytes = (New-IconPngBytes -Size $size)
    }
}

# Archivo ICO (formato estandar, cada imagen en PNG)
$file = [System.IO.File]::Create($icoPath)
$writer = New-Object System.IO.BinaryWriter($file)
try {
    $writer.Write([uint16]0)                  # reservado
    $writer.Write([uint16]1)                  # tipo: icono
    $writer.Write([uint16]$entries.Count)     # cantidad de imagenes

    $offset = 6 + (16 * $entries.Count)
    foreach ($entry in $entries) {
        $dimension = if ($entry.Size -ge 256) { 0 } else { $entry.Size }
        $writer.Write([byte]$dimension)                 # ancho
        $writer.Write([byte]$dimension)                 # alto
        $writer.Write([byte]0)                          # colores de paleta
        $writer.Write([byte]0)                          # reservado
        $writer.Write([uint16]1)                        # planos
        $writer.Write([uint16]32)                       # bits por pixel
        $writer.Write([uint32]$entry.Bytes.Length)      # tamano de la imagen
        $writer.Write([uint32]$offset)                  # desplazamiento
        $offset += $entry.Bytes.Length
    }

    foreach ($entry in $entries) {
        $writer.Write($entry.Bytes)
    }
} finally {
    $writer.Dispose()
    $file.Dispose()
}

Write-Host ("Icono generado: {0} ({1} KB, {2} tamanos)" -f $icoPath, [Math]::Round((Get-Item $icoPath).Length / 1KB, 1), $entries.Count) -ForegroundColor Green
