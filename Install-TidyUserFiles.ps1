<#
Install-TidyUserFiles.ps1
Creates a desktop shortcut (with a custom .ico) for TidyUserFiles.ps1.

- Installs to: %LOCALAPPDATA%\TidyUserFiles
- Creates icon: %LOCALAPPDATA%\TidyUserFiles\TidyUserFiles.ico
- Creates desktop shortcut: "Tidy User Files.lnk"
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

try {
    $desktop = [Environment]::GetFolderPath('Desktop')
    if ([string]::IsNullOrWhiteSpace($desktop)) {
        $desktop = Join-Path $env:USERPROFILE 'Desktop'
    }

    # Find TidyUserFiles.ps1 next to this installer first, then on Desktop
    $scriptDir = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($scriptDir) -and $MyInvocation.MyCommand.Path) {
        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    }

    $candidatePaths = @()
    if (-not [string]::IsNullOrWhiteSpace($scriptDir)) {
        $candidatePaths += (Join-Path $scriptDir 'TidyUserFiles.ps1')
    }
    $candidatePaths += (Join-Path $desktop 'TidyUserFiles.ps1')

    $sourceScript = $null
    foreach ($p in $candidatePaths) {
        if (Test-Path -LiteralPath $p) { $sourceScript = $p; break }
    }

    if (-not $sourceScript) {
        throw "Could not find TidyUserFiles.ps1. Place Install-TidyUserFiles.ps1 in the same folder as TidyUserFiles.ps1 (or on Desktop) and run again."
    }

    $installDir = Join-Path $env:LOCALAPPDATA 'TidyUserFiles'
    if (-not (Test-Path -LiteralPath $installDir)) {
        New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    }

    $installedScript = Join-Path $installDir 'TidyUserFiles.ps1'
    Copy-Item -LiteralPath $sourceScript -Destination $installedScript -Force

    $iconPath = Join-Path $installDir 'TidyUserFiles.ico'
    $iconCreated = $false

    # Try to build a simple .ico (folder + broom accent) using System.Drawing.
    # If icon creation fails (e.g. missing GDI+/System.Drawing), we fall back to a built-in Windows icon.
    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop

        function New-TidyIcon {
            param([string]$Path)

            $sizes = @(256, 64, 48, 32, 16)
            $pngBlobs = New-Object System.Collections.Generic.List[byte[]]
            $images = New-Object System.Collections.Generic.List[System.Drawing.Bitmap]

            foreach ($size in $sizes) {
                $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
                $g.Clear([System.Drawing.Color]::Transparent)

                # Colors
                $bg1 = [System.Drawing.Color]::FromArgb(255, 32, 120, 90)
                $bg2 = [System.Drawing.Color]::FromArgb(255, 18, 80, 60)
                $folder1 = [System.Drawing.Color]::FromArgb(255, 255, 204, 92)
                $folder2 = [System.Drawing.Color]::FromArgb(255, 235, 170, 50)
                $accent = [System.Drawing.Color]::FromArgb(255, 255, 255, 255)
                $accent2 = [System.Drawing.Color]::FromArgb(255, 230, 245, 255)

                # Background rounded square
                $pad = [int]([Math]::Max(1, $size * 0.06))
                $rect = New-Object System.Drawing.Rectangle($pad, $pad, ($size - 2*$pad), ($size - 2*$pad))
                $radius = [int]([Math]::Max(2, $size * 0.18))

                $path = New-Object System.Drawing.Drawing2D.GraphicsPath
                $diam = $radius * 2
                $path.AddArc($rect.X, $rect.Y, $diam, $diam, 180, 90)
                $path.AddArc($rect.Right - $diam, $rect.Y, $diam, $diam, 270, 90)
                $path.AddArc($rect.Right - $diam, $rect.Bottom - $diam, $diam, $diam, 0, 90)
                $path.AddArc($rect.X, $rect.Bottom - $diam, $diam, $diam, 90, 90)
                $path.CloseFigure()

                $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $bg1, $bg2, 45)
                $g.FillPath($bgBrush, $path)
                $bgBrush.Dispose()
                $path.Dispose()

                # Folder shape
                $fx = [int]($size * 0.18)
                $fy = [int]($size * 0.34)
                $fw = [int]($size * 0.64)
                $fh = [int]($size * 0.42)
                $tabW = [int]($size * 0.24)
                $tabH = [int]($size * 0.10)

                $folderRect = New-Object System.Drawing.Rectangle($fx, $fy, $fw, $fh)
                $tabRect = New-Object System.Drawing.Rectangle($fx, ($fy - $tabH + [int]($size*0.01)), $tabW, ($tabH + [int]($size*0.03)))

                $folderBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($folderRect, $folder1, $folder2, 90)
                $g.FillRectangle($folderBrush, $folderRect)
                $g.FillRectangle($folderBrush, $tabRect)
                $folderBrush.Dispose()

                # Folder outline
                $outlinePen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(90, 90, 50, 0), [Math]::Max(1, $size * 0.01))
                $g.DrawRectangle($outlinePen, $folderRect)
                $g.DrawRectangle($outlinePen, $tabRect)
                $outlinePen.Dispose()

                # "Broom/sparkle" accent to suggest tidy
                $penW = [Math]::Max(1, $size * 0.035)
                $pen = New-Object System.Drawing.Pen($accent, $penW)
                $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round

                $x1 = [int]($size * 0.62)
                $y1 = [int]($size * 0.30)
                $x2 = [int]($size * 0.78)
                $y2 = [int]($size * 0.48)
                $g.DrawLine($pen, $x1, $y1, $x2, $y2)
                $pen.Dispose()

                # Broom head
                $headW = [int]($size * 0.14)
                $headH = [int]($size * 0.10)
                $headRect = New-Object System.Drawing.Rectangle(([int]($x2 - $headW*0.45)), ([int]($y2 - $headH*0.2)), $headW, $headH)
                $headBrush = New-Object System.Drawing.SolidBrush($accent2)
                $g.FillRectangle($headBrush, $headRect)
                $headBrush.Dispose()
                $headPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(160, 40, 60, 70), [Math]::Max(1, $size * 0.01))
                $g.DrawRectangle($headPen, $headRect)
                $headPen.Dispose()

                # Sparkles
                $sparkPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(240, 255, 255, 255), [Math]::Max(1, $size * 0.018))
                $sparkPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                $sparkPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
                $sx = [int]($size * 0.34); $sy = [int]($size * 0.58)
                $s  = [int]($size * 0.05)
                $g.DrawLine($sparkPen, ($sx-$s), $sy, ($sx+$s), $sy)
                $g.DrawLine($sparkPen, $sx, ($sy-$s), $sx, ($sy+$s))
                $sx2 = [int]($size * 0.44); $sy2 = [int]($size * 0.66); $s2 = [int]($size * 0.035)
                $g.DrawLine($sparkPen, ($sx2-$s2), $sy2, ($sx2+$s2), $sy2)
                $g.DrawLine($sparkPen, $sx2, ($sy2-$s2), $sx2, ($sy2+$s2))
                $sparkPen.Dispose()

                $g.Dispose()

                # Save PNG bytes for ICO entry
                $ms = New-Object System.IO.MemoryStream
                $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
                $pngBlobs.Add($ms.ToArray()) | Out-Null
                $ms.Dispose()
                $images.Add($bmp) | Out-Null
            }

            # Write ICO file (PNG-compressed images)
            $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            $bw = New-Object System.IO.BinaryWriter($fs)

            try {
                $count = $pngBlobs.Count
                # ICONDIR
                $bw.Write([UInt16]0)      # reserved
                $bw.Write([UInt16]1)      # type = icon
                $bw.Write([UInt16]$count) # count

                # Precompute offsets
                $entrySize = 16
                $offset = 6 + ($entrySize * $count)

                for ($i = 0; $i -lt $count; $i++) {
                    $size = $sizes[$i]
                    $png = $pngBlobs[$i]
                    $widthByte  = if ($size -ge 256) { [byte]0 } else { [byte]$size } # 0 means 256
                    $heightByte = if ($size -ge 256) { [byte]0 } else { [byte]$size }

                    $bw.Write([byte]$widthByte)   # width
                    $bw.Write([byte]$heightByte)  # height
                    $bw.Write([byte]0)            # color count
                    $bw.Write([byte]0)            # reserved
                    $bw.Write([UInt16]1)          # planes
                    $bw.Write([UInt16]32)         # bit count
                    $bw.Write([UInt32]$png.Length) # bytes in resource
                    $bw.Write([UInt32]$offset)     # offset
                    $offset += $png.Length
                }

                # Image data
                for ($i = 0; $i -lt $count; $i++) {
                    $bw.Write($pngBlobs[$i])
                }
            }
            finally {
                $bw.Dispose()
                $fs.Dispose()
                foreach ($img in $images) { $img.Dispose() }
            }
        }

        New-TidyIcon -Path $iconPath
        if (Test-Path -LiteralPath $iconPath) { $iconCreated = $true }
    }
    catch {
        Write-Host "Warning: Could not create custom icon. A built-in Windows icon will be used instead." -ForegroundColor Yellow
        Write-Host "  ($($_.Exception.Message))" -ForegroundColor DarkYellow
        $iconCreated = $false
    }

    # Create desktop shortcut
    $shortcutPath = Join-Path $desktop 'Tidy User Files.lnk'
    $wsh = New-Object -ComObject WScript.Shell
    $shortcut = $wsh.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$installedScript`""
    $shortcut.WorkingDirectory = $desktop
    $shortcut.WindowStyle = 1
    if ($iconCreated -and (Test-Path -LiteralPath $iconPath)) {
        $shortcut.IconLocation = $iconPath
    } else {
        # Fallback: Windows shell icon
        $shortcut.IconLocation = "$env:SystemRoot\System32\shell32.dll,167"
    }
    $shortcut.Description = "Safely scan and tidy user files into Folder 1 on Desktop"
    $shortcut.Save()

    Write-Host ""
    Write-Host "Installed successfully." -ForegroundColor Green
    Write-Host "Installed script: $installedScript"
    if ($iconCreated -and (Test-Path -LiteralPath $iconPath)) {
        Write-Host "Icon:             $iconPath"
    } else {
        Write-Host "Icon:             (fallback Windows icon used)"
    }
    Write-Host "Desktop shortcut: $shortcutPath"
    Write-Host ""
    Write-Host "You can now launch it from the 'Tidy User Files' desktop shortcut."
    Write-Host ""
    Read-Host "Press Enter to close" | Out-Null
    exit 0
}
catch {
    Write-Host ""
    Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    try { Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray } catch {}
    Write-Host ""
    Read-Host "Press Enter to close" | Out-Null
    exit 1
}
