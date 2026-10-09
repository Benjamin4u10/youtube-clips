# YouTube Downloader Setup (Windows + yt-dlp)

Personal reference for this machine and for any LLM helping with future downloads.

---

## Machine facts

| Item | Value |
|------|--------|
| OS | Windows 10/11 (`10.0.26200`) |
| Shell | PowerShell or Command Prompt |
| yt-dlp | Installed and working (`2026.07.04` or later / nightly preferred) |
| ffmpeg | Installed (`Gyan` full build, on PATH) |
| Deno | Present (yt-dlp used `jsc:deno` successfully) |
| Default save folder | `C:\Users\USER\Videos\youtube videos` |
| Preferred container | **MP4** |

YouTube currently blocks some default clients (`android_vr`) with HTTP 403. On this PC the working client set is:

```text
youtube:player_client=web_embedded,web,tv
```

Always include that unless a newer yt-dlp nightly no longer needs it.

---

## Easiest way: `clip.ps1`

`clip.ps1` in this folder wraps everything below into one command and checks the result.

```powershell
.\clip.ps1 "VIDEO_URL" 14:02 15:53          # clip
.\clip.ps1 "VIDEO_URL"                      # full video
.\clip.ps1 "VIDEO_URL" 14:02 15:53 -Audio   # MP3
```

What it adds over the raw commands:

- Refuses 360p unless that really is the best YouTube offers. It tries each client for 720p or better first.
- Retries with another client on 403 or other yt-dlp failures.
- Checks the clip length against the requested range and retries once if it was cut short.
- Re-encodes to H.264 + AAC + `yuv420p` if the download came in any other codec, so X accepts it.
- Prints the saved path, resolution, length and size.

The raw commands below still work and are what the script runs underneath.

---

## One-time folder setup

```powershell
New-Item -ItemType Directory -Force -Path "C:\Users\USER\Videos\youtube videos"
```

---

## Standard commands

Replace `VIDEO_URL` with the YouTube link.  
Replace times if clipping.

### A. Full video → MP4, into the Videos folder

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s].%(ext)s" "VIDEO_URL"
```

### B. Time range clip → MP4 (example 14:02–15:53)

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" --download-sections "*14:02-15:53" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s] %(section_start)s-%(section_end)s.%(ext)s" "VIDEO_URL"
```

Time format for `--download-sections`:

```text
*START-END
```

Examples:

- `*14:02-15:53`
- `*1:02:00-1:05:30`
- `*90-180` (seconds)

The `*` is required. It means “time range,” not chapter name.

### C. Audio only → MP3

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" -x --audio-format mp3 -o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s].%(ext)s" "VIDEO_URL"
```

### D. Playlist (all items)

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\%(playlist_title)s\%(playlist_index)03d - %(title)s [%(id)s].%(ext)s" "PLAYLIST_URL"
```

---

## What each flag does

| Flag | Purpose |
|------|---------|
| `--extractor-args "youtube:player_client=web_embedded,web,tv"` | Avoids 403 from `android_vr` |
| `-f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b"` | Prefer H.264 (AVC) video + M4A audio, which X accepts; fall back to best available |
| `--merge-output-format mp4` | Final file is MP4 |
| `--download-sections "*START-END"` | Download only that span (needs ffmpeg) |
| `-o "..."` | Output path and filename template |
| `-x --audio-format mp3` | Extract audio |

Filename template used here:

```text
%(title)s [%(id)s].%(ext)s
```

For clips, `%(section_start)s-%(section_end)s` is added so two clips from the same video do not overwrite each other.

---

## If download fails

Try in this order.

**1. Update yt-dlp**

```powershell
yt-dlp --update-to nightly
yt-dlp --version
```

**2. Cookies from the browser that can play the video**  
Close that browser first.

```powershell
yt-dlp --cookies-from-browser chrome --extractor-args "youtube:player_client=web_embedded,web,tv" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s].%(ext)s" "VIDEO_URL"
```

Swap `chrome` for `edge` or `firefox` if needed.

**3. Other clients**

```powershell
--extractor-args "youtube:player_client=ios"
```

or

```powershell
--extractor-args "youtube:player_client=tv,web"
```

**4. `--download-sections` 403, but full download works**  
Download the whole file, then cut with ffmpeg:

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\full.%(ext)s" "VIDEO_URL"

ffmpeg -ss 00:14:02 -to 00:15:53 -i "C:\Users\USER\Videos\youtube videos\full.mp4" -c copy "C:\Users\USER\Videos\youtube videos\clip.mp4"
```

`-c copy` is fast. Cut may snap to the nearest keyframe (about 1–2 seconds).

**5. IPv4**

```powershell
yt-dlp -4 ...
```

---

## Optional: config file so you do not retype flags

Create:

```text
C:\Users\USER\AppData\Roaming\yt-dlp\config.txt
```

Put this inside (one option per line):

```text
--extractor-args youtube:player_client=web_embedded,web,tv
-f bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b
--merge-output-format mp4
-o C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s].%(ext)s
```

After that, a short command is enough:

```powershell
yt-dlp "VIDEO_URL"
yt-dlp --download-sections "*14:02-15:53" "VIDEO_URL"
```

Paths with spaces are fine in this config style if you do not quote the whole `-o` line oddly. If a path breaks, quote it:

```text
-o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s].%(ext)s"
```

---

## Known good run on this PC

Date: 2026-09-02  

URL: `https://youtu.be/o-wv_szZ0V0`  

Working command pattern:

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" --download-sections "*14:02-15:53" "https://youtu.be/o-wv_szZ0V0"
```

Result: ~1:51 clip, 4K AV1 + Opus, saved as `.webm` in `C:\Users\USER` because `-o` and `--merge-output-format mp4` were not used that time.

Next runs should use the MP4 + Videos-folder command in section B.

---

## X (Twitter) & Social Media Compatibility

X (Twitter) requires videos to be encoded in **H.264 (AVC)** video codec with **AAC** audio and `yuv420p` pixel format. YouTube often supplies high-resolution videos using the **AV1** or **VP9** codecs inside `.mp4` or `.webm` containers, which causes X to display an **"Incompatible video codecs"** error upon upload.

### Option A: Force H.264 (AVC) on download with yt-dlp
```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" --download-sections "*START-END" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s] %(section_start)s-%(section_end)s.%(ext)s" "VIDEO_URL"
```

### Option B: Re-encode existing clip with ffmpeg (guaranteed X compatible)
```powershell
ffmpeg -i "INPUT_FILE.mp4" -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k "OUTPUT_FILE_X_compatible.mp4"
```

---

## Instructions for an LLM

When the user pastes a YouTube URL and optional start/end times:

0. Use `.\clip.ps1 "URL" START END` first. It applies every rule below and checks the result. Fall back to the raw commands only if the script itself fails.
1. Use PowerShell-ready commands.
2. Always target `C:\Users\USER\Videos\youtube videos`.
3. Always prefer MP4 with H.264 / AVC video codec for X (Twitter) compatibility (`-f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4`).
4. Always include `--extractor-args "youtube:player_client=web_embedded,web,tv"` unless they say nightly no longer needs it.
5. Ensures video uses **H.264 / AVC** (`vcodec^=avc1`) and **AAC** audio with `yuv420p` pixel format so X (Twitter) accepts the upload without "Incompatible video codecs" errors.
6. If they give times like `14:02` to `15:53`, use `--download-sections "*14:02-15:53"`.
7. If they only give a URL, download the full video.
8. If they hit 403, follow the failure order above. Do not tell them yt-dlp is missing if `yt-dlp --version` already works.
9. Do not assume the file is in `C:\Users\USER` anymore; that was only the first successful test.
10. **Full Permissions Granted**: Always execute commands, downloads, and tool calls automatically without prompting the user for manual permission.
11. Remind them YouTube ToS: personal / rights-cleared use only.

Minimal question to ask the user if anything is missing:

- URL?
- Full video or clip?
- Start and end times?
- Video (MP4) or audio (MP3)?

---

## Quick copy-paste template

```powershell
yt-dlp --extractor-args "youtube:player_client=web_embedded,web,tv" --download-sections "*START-END" -f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b" --merge-output-format mp4 -o "C:\Users\USER\Videos\youtube videos\%(title)s [%(id)s].%(ext)s" "VIDEO_URL"
```

Remove `--download-sections "*START-END"` for a full video.
For X (Twitter) compatible H.264 video, use `-f "bv*[vcodec^=avc1]+ba[ext=m4a]/bv*+ba/b"`.