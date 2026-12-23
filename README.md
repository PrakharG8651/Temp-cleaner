# Cross Platform Cleaner

Lightweight, zero-dependency cleanup scripts for **Windows**, **macOS**, and **Linux**. Safely clears temporary and cache files with dry-run previews, confirmation prompts, and built-in path guards.

## Download

Grab only the archive for your operating system from the [latest release](https://github.com/PrakharG8651/Windows-temp-cleaner/releases/latest):

| OS | Download | Script |
| :--- | :--- | :--- |
| **Windows** | [temp-cleaner-windows.zip](https://github.com/PrakharG8651/Windows-temp-cleaner/releases/latest/download/temp-cleaner-windows.zip) | `CleanTempFiles.bat` |
| **macOS** | [temp-cleaner-macos.zip](https://github.com/PrakharG8651/Windows-temp-cleaner/releases/latest/download/temp-cleaner-macos.zip) | `clean_temp.sh` |
| **Linux** | [temp-cleaner-linux.zip](https://github.com/PrakharG8651/Windows-temp-cleaner/releases/latest/download/temp-cleaner-linux.zip) | `clean_temp.sh` |

Verify downloads with [SHA256SUMS.txt](https://github.com/PrakharG8651/Windows-temp-cleaner/releases/latest/download/SHA256SUMS.txt).

## Quick Start

Unzip the archive for your OS, then run it:

**Windows**
- Double-click `CleanTempFiles.bat` to clean `%TEMP%`.
- Right-click → **Run as administrator** to also clean `C:\Windows\Temp`.
- Or preview first in Command Prompt: `CleanTempFiles.bat --dry-run`

**macOS & Linux**
```bash
./clean_temp.sh --dry-run   # preview what would be removed
./clean_temp.sh             # run interactively
```
If your unzip tool strips permissions, run `chmod +x clean_temp.sh` first.

## What Gets Cleaned

| OS | Locations | Notes |
| :--- | :--- | :--- |
| **Windows** | `%TEMP%`, `%SystemRoot%\Temp` (admin only) | Contents only; `C:\Windows\Prefetch` is intentionally untouched |
| **macOS** | `/tmp` (your files only), `~/Library/Caches` | Default 1-day age filter; skips symlinks, sockets, pipes |
| **Linux** | `/tmp` (your files only), `${XDG_CACHE_HOME:-~/.cache}` | Default 1-day age filter; skips symlinks, sockets, pipes |

## Options

| Flag | Platforms | Description |
| :--- | :--- | :--- |
| `--dry-run`, `-n` | All | Preview eligible items without deleting anything |
| `--yes`, `-y` | All | Skip the confirmation prompt (also skips `pause` on Windows) |
| `--days N`, `-d N` | macOS, Linux | Only remove files older than `N` days (default: `1`; `0` for all) |
| `--help`, `-h` | All | Show usage information |

*(Windows also accepts `/dry-run`, `/y`, and `/?`.)*

## Safety

- **Contents only:** Never deletes root temp or cache folders.
- **Path guards:** Refuses empty paths, drive roots, `$HOME`, `%USERPROFILE%`, and critical system directories.
- **Link safe:** Skips top-level junctions/symlinks on Windows and never follows symlinks on macOS/Linux.
- **No `sudo` needed:** Running with `sudo` on macOS/Linux triggers a warning and skips user cache cleanup so root's files aren't affected.
- **In-use & protected files:** Open or OS-protected files are skipped cleanly and counted in the summary.

> Clearing `~/Library/Caches` or `~/.cache` may make apps or dev tools rebuild/re-download cached data on next launch. Preview with `--dry-run` first (especially before using `--days 0`).

## Building from Source

This repo has no build step — scripts live in `windows/`, `macos/`, and `linux/`.

```bash
git clone https://github.com/PrakharG8651/Windows-temp-cleaner.git
```

## License

[MIT](LICENSE) — provided as-is; always review scripts before running them.
