<#
merge_video.ps1

Downloads a portable ffmpeg build if ffmpeg isn't available, then merges
assets/videos/background.mp4 (video) with assets/videos/Download.mp4 (audio)
into assets/videos/background_with_audio.mp4

Run from the project folder (PowerShell):
  powershell -ExecutionPolicy Bypass -File .\merge_video.ps1

#>

Set-StrictMode -Version Latest

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $repoRoot

$videoFile = Join-Path $repoRoot 'assets\videos\background.mp4'
$audioFile = Join-Path $repoRoot 'assets\videos\Download.mp4'
$outFile   = Join-Path $repoRoot 'assets\videos\background_with_audio.mp4'

if (-not (Test-Path $videoFile)) { Write-Error "Missing video: $videoFile"; Pop-Location; exit 1 }
if (-not (Test-Path $audioFile)) { Write-Error "Missing audio: $audioFile"; Pop-Location; exit 1 }

function Find-FFmpeg {
    # prefer global ffmpeg
    $global = Get-Command ffmpeg -ErrorAction SilentlyContinue
    if ($global) { return $global.Source }

    # look for a local tools folder
    $localExe = Join-Path $repoRoot 'tools\ffmpeg\bin\ffmpeg.exe'
    if (Test-Path $localExe) { return $localExe }

    return $null
}

$ff = Find-FFmpeg
if (-not $ff) {
    Write-Host "ffmpeg not found. Downloading a portable build to .\tools\ffmpeg (this may take a minute)..."
    $toolsDir = Join-Path $repoRoot 'tools'
    New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null

    $zipUrl = 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip'
    $zipPath = Join-Path $toolsDir 'ffmpeg.zip'

    Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing

    Write-Host 'Extracting...'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $toolsDir)

    # Expect extraction creates a folder like ffmpeg-xxxx\ (search for ffmpeg.exe)
    $ffExe = Get-ChildItem -Path $toolsDir -Recurse -Filter 'ffmpeg.exe' | Select-Object -First 1
    if (-not $ffExe) { Write-Error 'Failed to find ffmpeg.exe after extraction.'; Pop-Location; exit 1 }
    $ff = $ffExe.FullName
    Write-Host "Using ffmpeg: $ff"
}

Write-Host 'Merging video (copying video stream, using audio from Download.mp4)...'

$args = @(
    '-i', $videoFile,
    '-i', $audioFile,
    '-map', '0:v',
    '-map', '1:a',
    '-c:v', 'copy',
    '-c:a', 'aac',
    '-b:a', '192k',
    $outFile
)

& $ff @args

if ($LASTEXITCODE -eq 0) {
    Write-Host "Success: created $outFile"
} else {
    Write-Error "ffmpeg failed (exit code $LASTEXITCODE)"
}

Pop-Location
