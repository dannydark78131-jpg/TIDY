<# 
TidyUserFiles.ps1
Safely scans and organizes user files into categorized folders inside "Folder 1" on the Desktop.

- No deletions (moves only)
- Dry-run mode available (recommended first)
- Confirmation required before moving
- Skips system/hidden files, AppData, desktop shortcuts, and protected locations
- Creates a log file in the destination folder
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

try {

function Get-UniquePath {
    param(
        [string]$Directory,
        [string]$FileName
    )
    $base = [System.IO.Path]::GetFileNameWithoutExtension($FileName)
    $ext  = [System.IO.Path]::GetExtension($FileName)
    $candidate = Join-Path $Directory $FileName
    $i = 1
    while (Test-Path -LiteralPath $candidate) {
        $candidate = Join-Path $Directory ("{0} ({1}){2}" -f $base, $i, $ext)
        $i++
    }
    return $candidate
}

function Get-Category {
    param([string]$Extension)
    $ext = ""
    if ($null -ne $Extension) { $ext = [string]$Extension.ToLowerInvariant() }
    $map = @{
        'Documents' = @('.pdf','.doc','.docx','.txt','.rtf','.odt','.xls','.xlsx','.csv','.ppt','.pptx','.md','.one','.pages','.numbers','.key')
        'Images'    = @('.jpg','.jpeg','.png','.gif','.bmp','.tif','.tiff','.webp','.heic','.svg','.ico','.raw','.psd')
        'Videos'    = @('.mp4','.mkv','.avi','.mov','.wmv','.flv','.webm','.m4v','.mpeg','.mpg','.3gp')
        'Audio'     = @('.mp3','.wav','.flac','.aac','.ogg','.m4a','.wma','.aiff','.opus')
        'Archives'  = @('.zip','.rar','.7z','.tar','.gz','.bz2','.xz','.iso','.cab')
        'Installers'= @('.exe','.msi','.msix','.appx','.bat','.cmd','.ps1')
        'Code'      = @('.py','.js','.ts','.html','.css','.json','.xml','.yml','.yaml','.sql','.java','.c','.cpp','.cs','.php','.rb','.go','.rs','.sh')
        'Fonts'     = @('.ttf','.otf','.woff','.woff2')
        'Ebooks'    = @('.epub','.mobi','.azw','.azw3','.fb2')
    }
    foreach ($cat in $map.Keys) {
        if ($map[$cat] -contains $ext) { return $cat }
    }
    return 'Other'
}

function Pause-End {
    Write-Host ""
    Read-Host "Press Enter to close" | Out-Null
}

# --- Header ---
$host.UI.RawUI.WindowTitle = "Safe User File Tidy-Up"
Clear-Host
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "           SAFE USER FILE TIDY-UP TOOL (PowerShell)       " -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host ""
Write-Host "This tool scans common user folders and organizes files"
Write-Host "into categorized folders inside ""Folder 1"" on your Desktop."
Write-Host ""
Write-Host "No files are deleted. Files are MOVED (not copied)."
Write-Host "A log file is created in the destination folder."
Write-Host ""
Write-Host "----------------------------------------------------------"

# --- User choices ---
Write-Host ""
Write-Host "Choose scan scope:" -ForegroundColor Cyan
Write-Host "  [1] Common folders only (Downloads, Documents, Pictures, Videos, Music, Desktop files)  [Recommended]"
Write-Host "  [2] Entire user profile (EXCLUDES AppData, system/hidden folders, and Windows dirs)"
Write-Host ""
$scopeChoice = Read-Host "Enter 1 or 2 (default 1)"
if ([string]::IsNullOrWhiteSpace($scopeChoice)) { $scopeChoice = '1' }

Write-Host ""
Write-Host "Choose mode:" -ForegroundColor Cyan
Write-Host "  [1] Dry run (preview only - no files will be moved)  [Recommended first]"
Write-Host "  [2] Move files now"
Write-Host ""
$modeChoice = Read-Host "Enter 1 or 2 (default 1)"
if ([string]::IsNullOrWhiteSpace($modeChoice)) { $modeChoice = '1' }
$dryRun = $modeChoice -ne '2'

$userProfile = [Environment]::GetFolderPath('UserProfile')
$desktop     = [Environment]::GetFolderPath('Desktop')

if ([string]::IsNullOrWhiteSpace($desktop)) {
    $desktop = Join-Path $userProfile 'Desktop'
}

# Destination: Folder 1 on Desktop (as requested)
$destRoot = Join-Path $desktop 'Folder 1'

# Build source list
$sources = @()
if ($scopeChoice -eq '2') {
    $sources = @($userProfile)
    $scanMode = 'EntireUserProfile'
} else {
    $scanMode = 'CommonFolders'
    $candidates = @(
        (Join-Path $userProfile 'Downloads'),
        [Environment]::GetFolderPath('MyDocuments'),
        [Environment]::GetFolderPath('MyPictures'),
        [Environment]::GetFolderPath('MyVideos'),
        [Environment]::GetFolderPath('MyMusic'),
        $desktop
    )
    foreach ($c in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path -LiteralPath $c)) { $sources += $c }
    }
}

# Remove duplicate sources
$sources = $sources | Select-Object -Unique

if (-not $sources -or $sources.Count -eq 0) {
    Write-Host "No source folders found. Nothing to do." -ForegroundColor Yellow
    Pause-End
    exit 0
}

$timestamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'

# Folders/files to exclude (safety)
$excludeNames = @(
    'AppData', 'Application Data', 'Local Settings', 'Cookies', 'NetHood',
    'PrintHood', 'Recent', 'SendTo', 'Start Menu', 'Templates',
    'NTUSER.DAT', 'ntuser.dat.LOG1', 'ntuser.dat.LOG2', 'ntuser.ini',
    'Microsoft', 'Windows', 'Program Files', 'Program Files (x86)',
    '$Recycle.Bin', 'System Volume Information', 'Recovery', 'PerfLogs'
)

# Script names to skip if found on desktop
$selfNames = @('TidyUserFiles.bat', 'TidyUserFiles.ps1', 'Install-TidyUserFiles.ps1')

Write-Host ""
Write-Host "Scan scope: $scanMode" -ForegroundColor White
Write-Host "Sources:" -ForegroundColor White
$sources | ForEach-Object { Write-Host "  - $_" }
Write-Host "Destination: $destRoot" -ForegroundColor White
if ($dryRun) {
    Write-Host "Mode: DRY RUN (no changes)" -ForegroundColor Yellow
} else {
    Write-Host "Mode: MOVE FILES" -ForegroundColor Green
}
Write-Host ""

if (-not $dryRun) {
    $confirm = Read-Host "This will MOVE files into categorized folders inside 'Folder 1' on your Desktop. Type YES to continue"
    if ($confirm -ne 'YES') {
        Write-Host "Cancelled. No files were moved." -ForegroundColor Yellow
        Pause-End
        exit 0
    }
}

# Collect files
Write-Host "Scanning..." -ForegroundColor Cyan
$files = New-Object System.Collections.Generic.List[System.IO.FileInfo]

foreach ($src in $sources) {
    if (-not (Test-Path -LiteralPath $src)) { continue }

    $items = @()
    try {
        # For Desktop source, only take top-level files (avoid moving folders)
        if ($src.TrimEnd('\') -ieq $desktop.TrimEnd('\')) {
            $items = @(Get-ChildItem -LiteralPath $src -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer })
        } else {
            # Recurse for normal folders. Errors on inaccessible dirs are silently skipped.
            $items = @(Get-ChildItem -LiteralPath $src -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer })
        }
    } catch {
        Write-Host "Warning: could not scan $src : $($_.Exception.Message)" -ForegroundColor Yellow
        continue
    }

    foreach ($item in $items) {
        try {
            # Skip hidden/system/reparse points
            if (($item.Attributes -band [IO.FileAttributes]::System) -ne 0) { continue }
            if (($item.Attributes -band [IO.FileAttributes]::Hidden) -ne 0) { continue }
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { continue }

            # Skip this tool's scripts
            if ($selfNames -contains $item.Name) { continue }

            # Skip anything already inside the destination folder
            $destPrefix = $destRoot.TrimEnd('\') + '\'
            if ($item.FullName.StartsWith($destPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            if ($item.FullName -ieq $destRoot) { continue }

            # Skip files in excluded directory names
            $skip = $false
            $pathParts = $item.FullName.Split([IO.Path]::DirectorySeparatorChar)
            foreach ($part in $pathParts) {
                if ($excludeNames -contains $part) { $skip = $true; break }
            }
            if ($skip) { continue }

            # For whole-profile scan, also exclude AppData path explicitly
            $appData = Join-Path $userProfile 'AppData'
            if ($item.FullName.StartsWith($appData, [System.StringComparison]::OrdinalIgnoreCase)) { continue }

            # Don't move desktop shortcuts (to avoid breaking desktop shortcuts)
            if ($src.TrimEnd('\') -ieq $desktop.TrimEnd('\') -and $item.Extension -ieq '.lnk') { continue }

            # Don't move desktop.ini or thumbs.db
            if ($item.Name -ieq 'desktop.ini' -or $item.Name -ieq 'thumbs.db') { continue }

            $files.Add($item) | Out-Null
        } catch {
            # Skip problematic file entries
            continue
        }
    }
}

# De-duplicate
$unique = @{}
$deduped = New-Object System.Collections.Generic.List[System.IO.FileInfo]
foreach ($f in $files) {
    $key = $f.FullName.ToLowerInvariant()
    if (-not $unique.ContainsKey($key)) {
        $unique[$key] = $true
        $deduped.Add($f) | Out-Null
    }
}
$files = $deduped

if ($files.Count -eq 0) {
    Write-Host "No files found to organize." -ForegroundColor Yellow
    Pause-End
    exit 0
}

Write-Host "Found $($files.Count) file(s) to organize." -ForegroundColor Cyan
Write-Host ""

# Plan / execute
$logLines = New-Object System.Collections.Generic.List[string]
$logLines.Add("Tidy User Files Log")
$logLines.Add("Time: $(Get-Date)")
$logLines.Add("Computer: $env:COMPUTERNAME")
$logLines.Add("User: $env:USERNAME")
$logLines.Add("Scope: $scanMode")
$logLines.Add("Mode: $(if ($dryRun) { 'DRY RUN' } else { 'MOVE' })")
$logLines.Add("Destination: $destRoot")
$logLines.Add("Sources:")
foreach ($s in $sources) { $logLines.Add("  - $s") }
$logLines.Add("")
$logLines.Add(("{0,-10} {1}" -f "ACTION", "PATH"))
$logLines.Add(("-" * 100))

$moved = 0
$errors = 0
$byCategory = @{}

foreach ($file in $files) {
    $category = Get-Category -Extension $file.Extension
    $targetDir = Join-Path $destRoot $category
    $targetPath = Get-UniquePath -Directory $targetDir -FileName $file.Name

    if ($dryRun) {
        Write-Host "[PREVIEW] " -ForegroundColor DarkYellow -NoNewline
        Write-Host "$($file.FullName)"
        Write-Host "          -> $targetPath" -ForegroundColor DarkGray
        $logLines.Add("PREVIEW  [$category] $($file.FullName)  ==>  $targetPath")
    } else {
        try {
            if (-not (Test-Path -LiteralPath $targetDir)) {
                New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
            }
            # Ensure target path is still unique at move time
            $finalTarget = Get-UniquePath -Directory $targetDir -FileName $file.Name
            Move-Item -LiteralPath $file.FullName -Destination $finalTarget -Force
            Write-Host "[MOVED] " -ForegroundColor Green -NoNewline
            Write-Host "$($file.Name) -> $category\"
            $logLines.Add("MOVED    [$category] $($file.FullName)  ==>  $finalTarget")
            $moved++
            if (-not $byCategory.ContainsKey($category)) { $byCategory[$category] = 0 }
            $byCategory[$category]++
        } catch {
            Write-Host "[ERROR] " -ForegroundColor Red -NoNewline
            Write-Host "$($file.FullName): $($_.Exception.Message)"
            $logLines.Add("ERROR    $($file.FullName) :: $($_.Exception.Message)")
            $errors++
        }
    }
}

# Save log
try {
    if (-not (Test-Path -LiteralPath $destRoot)) {
        New-Item -ItemType Directory -Path $destRoot -Force | Out-Null
    }
    $logPath = Join-Path $destRoot ("tidy-log-" + $timestamp + ".txt")
    $logLines.Add("")
    $logLines.Add(("-" * 100))
    $logLines.Add("Summary:")
    $logLines.Add("  Total files found: $($files.Count)")
    if (-not $dryRun) {
        $logLines.Add("  Moved: $moved")
        $logLines.Add("  Errors: $errors")
        foreach ($k in ($byCategory.Keys | Sort-Object)) {
            $logLines.Add("  ${k}: $($byCategory[$k])")
        }
    } else {
        $logLines.Add("  (Dry run - no files were moved)")
    }
    $logLines | Out-File -LiteralPath $logPath -Encoding UTF8
    Write-Host ""
    Write-Host "Log saved to: $logPath" -ForegroundColor Cyan
} catch {
    Write-Host "Could not save log: $($_.Exception.Message)" -ForegroundColor Yellow
}

# Summary
Write-Host ""
Write-Host "==================== SUMMARY ====================" -ForegroundColor White
Write-Host "Files found: $($files.Count)"
if ($dryRun) {
    Write-Host "Dry run complete. No files were moved." -ForegroundColor Yellow
    Write-Host "Run again and choose option [2] to actually move files." -ForegroundColor Yellow
} else {
    Write-Host "Moved: $moved" -ForegroundColor Green
    if ($errors -gt 0) {
        Write-Host "Errors: $errors" -ForegroundColor Red
    } else {
        Write-Host "Errors: $errors" -ForegroundColor Green
    }
    if ($byCategory.Count -gt 0) {
        Write-Host "By category:"
        foreach ($k in ($byCategory.Keys | Sort-Object)) {
            Write-Host "  ${k}: $($byCategory[$k])"
        }
    }
    Write-Host ""
    Write-Host "Files placed in: $destRoot" -ForegroundColor Green
}
Write-Host "=================================================" -ForegroundColor White

Pause-End
exit 0

} catch {
    Write-Host ""
    Write-Host "[FATAL ERROR] $($_.Exception.Message)" -ForegroundColor Red
    try { Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray } catch {}
    Write-Host ""
    Read-Host "Press Enter to close" | Out-Null
    exit 1
}
