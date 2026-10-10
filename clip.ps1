<#
.SYNOPSIS
Download a YouTube video or clip as an X (Twitter) compatible MP4, and check the result.

.DESCRIPTION
Wraps yt-dlp + ffmpeg. After each download it checks the file and retries with a
different YouTube client if the result is low resolution or cut short. If the video
is not H.264 + AAC + yuv420p it is re-encoded so X accepts the upload.

.EXAMPLE
.\clip.ps1 https://youtu.be/VIDEO_ID 14:02 15:53
Clip from 14:02 to 15:53.

.EXAMPLE
.\clip.ps1 https://youtu.be/VIDEO_ID
Full video.

.EXAMPLE
.\clip.ps1 https://youtu.be/VIDEO_ID 14:02 15:53 -Audio
Same range as MP3.
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Url,
    [Parameter(Position = 1)][string]$Start,
    [Parameter(Position = 2)][string]$End,
    [switch]$Audio,
    [string]$OutDir = "C:\Users\USER\Videos\youtube videos"
)

function ConvertTo-Seconds([string]$Time) {
    $total = 0
    foreach ($part in $Time.Split(':')) { $total = $total * 60 + [double]$part }
    return $total
}

if ([bool]$Start -ne [bool]$End) {
    Write-Host "Give both a start and an end time, or neither for the full video." -ForegroundColor Red
    exit 2
}

$isClip = [bool]$Start
$wantSeconds = $null
if ($isClip) {
    $wantSeconds = (ConvertTo-Seconds $End) - (ConvertTo-Seconds $Start)
    if ($wantSeconds -le 0) {
        Write-Host "End time must be after start time." -ForegroundColor Red
        exit 2
    }
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# YouTube sometimes hands a client only a 360p stream, or blocks it with 403.
# Each client is tried with the strict format first (720p or better), and only
# then with the permissive one, so 360p is a last resort instead of a silent result.
$clients = @('web_embedded,web,tv', 'default', 'tv,web')
if ($Audio) {
    $formats = @('ba/b')
} else {
    $formats = @(
        'bv*[vcodec^=avc1][height>=720]+ba[ext=m4a]/bv*[height>=720][height<=1080]+ba/b[height>=720]',
        'bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b'
    )
}

$name = '%(title)s [%(id)s]'
if ($isClip) { $name += ' %(section_start)s-%(section_end)s' }
$template = Join-Path $OutDir "$name.%(ext)s"
$pathFile = Join-Path $env:TEMP ("clip-path-{0}.txt" -f $PID)

$saved = $null
$info = $null
$problem = $null
$retriedShort = $false

:attempts foreach ($format in $formats) {
    foreach ($client in $clients) {
        $ytArgs = @('--no-playlist', '--force-overwrites', '-f', $format, '-o', $template,
                    '--print-to-file', 'after_move:filepath', $pathFile)
        if ($client -ne 'default') { $ytArgs += @('--extractor-args', "youtube:player_client=$client") }
        if ($isClip) { $ytArgs += @('--download-sections', "*$Start-$End") }
        if ($Audio) { $ytArgs += @('-x', '--audio-format', 'mp3') } else { $ytArgs += @('--merge-output-format', 'mp4') }

        Write-Host "`n--- Trying client: $client ---" -ForegroundColor Cyan
        Remove-Item -LiteralPath $pathFile -ErrorAction SilentlyContinue
        & yt-dlp @ytArgs $Url
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $pathFile)) {
            # Keep the reason an earlier result was rejected; a failed retry doesn't change it.
            if (-not $saved) { $problem = "yt-dlp failed with client $client" }
            continue
        }

        $saved = Get-Content -LiteralPath $pathFile -Encoding UTF8 | Select-Object -Last 1
        $info = & ffprobe -v error -show_entries 'stream=codec_type,codec_name,width,height,pix_fmt:format=duration' -of json $saved | Out-String | ConvertFrom-Json
        $seconds = [double]$info.format.duration

        if ($isClip -and [math]::Abs($seconds - $wantSeconds) -gt 2) {
            $problem = "clip is {0:N0}s but {1:N0}s was requested" -f $seconds, $wantSeconds
            # One retry only: an end time past the end of the video would never match.
            if (-not $retriedShort) {
                $retriedShort = $true
                Write-Host "Result looks cut short ($problem). Retrying." -ForegroundColor Yellow
                continue
            }
            break attempts
        }
        $problem = $null
        break attempts
    }
}
Remove-Item -LiteralPath $pathFile -ErrorAction SilentlyContinue

# --force-overwrites means a failed retry can delete the earlier file at the same path.
if ($saved -and -not (Test-Path -LiteralPath $saved)) { $saved = $null }

if (-not $saved) {
    Write-Host "`nDownload failed: $problem." -ForegroundColor Red
    Write-Host "Try 'yt-dlp --update-to nightly', then see 'If download fails' in the setup notes."
    exit 1
}

$video = $info.streams | Where-Object { $_.codec_type -eq 'video' } | Select-Object -First 1
$sound = $info.streams | Where-Object { $_.codec_type -eq 'audio' } | Select-Object -First 1

# X rejects anything that is not H.264 + AAC + yuv420p ("Incompatible video codecs").
if (-not $Audio -and ($video.codec_name -ne 'h264' -or $video.pix_fmt -ne 'yuv420p' -or $sound.codec_name -ne 'aac')) {
    Write-Host "`nRe-encoding for X ($($video.codec_name)/$($sound.codec_name) -> h264/aac)..." -ForegroundColor Cyan
    $fixed = [IO.Path]::ChangeExtension($saved, '.x.mp4')
    & ffmpeg -y -v error -stats -i $saved -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart $fixed
    if ($LASTEXITCODE -eq 0) {
        Move-Item -LiteralPath $fixed -Destination $saved -Force
    } else {
        Remove-Item -LiteralPath $fixed -ErrorAction SilentlyContinue
        $problem = "re-encode failed, file is still $($video.codec_name) and X may reject it"
    }
}

$size = (Get-Item -LiteralPath $saved).Length / 1MB
$shape = if ($Audio) { 'audio' } else { "$($video.width)x$($video.height)" }
Write-Host ("`nSaved: {0}" -f $saved) -ForegroundColor Green
Write-Host ("       {0}, {1:N0}s, {2:N1} MB" -f $shape, [double]$info.format.duration, $size)

if (-not $Audio -and [int]$video.height -lt 720) {
    Write-Host "Note: only $($video.height)p was available from YouTube for this one." -ForegroundColor Yellow
}
if ($problem) {
    Write-Host "Warning: $problem." -ForegroundColor Yellow
    exit 3
}
