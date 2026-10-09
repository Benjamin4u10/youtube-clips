# Agent Rules & User Preferences

## Permissions & Autonomy
- **Full Permissions Granted**: Always execute commands, file edits, downloads, and system calls automatically without requiring manual user confirmation or approval prompts in this workspace.
- Proceed directly with executing `yt-dlp`, `ffmpeg`, PowerShell commands, and background tasks.

## Clipping
- When given a YouTube URL (and optional start/end times), run `.\clip.ps1 "URL" START END`. Omit the times for a full video; add `-Audio` for MP3.
- Details and manual fallback commands are in `YouTube_Downloader Setup.md`.
