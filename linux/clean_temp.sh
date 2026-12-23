#!/usr/bin/env bash
set -euo pipefail

# Cross Platform Cleaner - Linux Temp & Cache Cleanup Script
# Safely removes old temporary files owned by you in /tmp and contents of ~/.cache
# (or $XDG_CACHE_HOME). Never deletes the target folders themselves.

DRY_RUN=0
AUTO_YES=0
DAYS=1
CURRENT_UID="$(id -u)"

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

Safely removes temporary and cache files inside:
  - /tmp (only files owned by you; skips sockets, pipes, and symlinks)
  - \${XDG_CACHE_HOME:-~/.cache} (skipped if run with sudo)

Options:
  --dry-run, -n       Show what would be removed without deleting anything
  --days, -d N        Only remove files older than N days (default: 1; use 0 for all)
  --yes, -y           Skip confirmation prompt
  --help, -h          Show this help message
EOF
}

human_kb() {
    awk -v kb="${1:-0}" 'BEGIN {
        if (kb >= 1048576) printf "%.2f GB", kb / 1048576;
        else if (kb >= 1024) printf "%.2f MB", kb / 1024;
        else printf "%d KB", kb;
    }'
}

resolve_dir() {
    (cd "$1" 2>/dev/null && pwd -P) || true
}

is_safe_target() {
    local path="$1"
    local home_resolved=""

    [ -n "$path" ] || return 1
    [ -d "$path" ] || return 1

    if [ -n "${HOME:-}" ]; then
        home_resolved="$(resolve_dir "$HOME")"
    fi

    case "$path" in
        /|/bin|/boot|/dev|/etc|/home|/lib|/lib64|/opt|/proc|/root|/run|/sbin|/sys|/usr|/var)
            return 1
            ;;
    esac

    if [ -n "$home_resolved" ] && [ "$path" = "$home_resolved" ]; then
        return 1
    fi

    return 0
}

dir_size_kb() {
    local path="$1"
    du -sk "$path" 2>/dev/null | awk 'NR==1 {print $1 + 0}' || echo 0
}

clean_target() {
    local raw_path="$1"
    local only_owned="$2"
    local label="$3"
    local target

    if [ -z "$raw_path" ] || [ ! -d "$raw_path" ]; then
        echo "[SKIP] $label not found: ${raw_path:-<unset>}"
        return 0
    fi

    target="$(resolve_dir "$raw_path")"
    if ! is_safe_target "$target"; then
        echo "[SKIP] Refusing to clean unsafe path: $target"
        return 0
    fi

    # Build find predicates safely (compatible with GNU and BSD find)
    local find_args=(-P "$target" -mindepth 1)
    if [ "$only_owned" -eq 1 ]; then
        find_args+=(-user "$CURRENT_UID")
    fi

    local file_args=("${find_args[@]}" -type f)
    if [ "$DAYS" -gt 0 ]; then
        file_args+=(-mmin "+$((DAYS * 1440))")
    fi

    echo "Scanning: $label ($target)"

    local matched_count=0
    local shown=0
    while IFS= read -r -d '' item; do
        matched_count=$((matched_count + 1))
        if [ "$DRY_RUN" -eq 1 ] && [ "$shown" -lt 25 ]; then
            echo "  [would delete] $item"
            shown=$((shown + 1))
        fi
    done < <(find "${file_args[@]}" -print0 2>/dev/null || true)

    if [ "$DRY_RUN" -eq 1 ]; then
        if [ "$matched_count" -gt 25 ]; then
            echo "  ... and $((matched_count - 25)) more file(s)"
        fi
        echo "  Eligible files: $matched_count"
        return 0
    fi

    if [ "$matched_count" -eq 0 ]; then
        if [ "$DAYS" -gt 0 ]; then
            echo "  Nothing older than $DAYS day(s) to remove."
        else
            echo "  Nothing to remove."
        fi
        return 0
    fi

    local before_kb=0
    local after_kb=0
    if [ "$only_owned" -eq 0 ]; then
        before_kb="$(dir_size_kb "$target")"
    fi

    local deleted=0
    local failed=0
    while IFS= read -r -d '' item; do
        if rm -f -- "$item" 2>/dev/null; then
            deleted=$((deleted + 1))
        else
            failed=$((failed + 1))
        fi
    done < <(find "${file_args[@]}" -print0 2>/dev/null || true)

    # Remove empty subdirectories left behind (never removes $target itself)
    find "${find_args[@]}" -type d -empty -delete 2>/dev/null || true

    echo "  Removed $deleted file(s)."
    if [ "$failed" -gt 0 ]; then
        echo "  Skipped $failed protected/in-use file(s)."
    fi

    if [ "$only_owned" -eq 0 ]; then
        after_kb="$(dir_size_kb "$target")"
        if [ "$before_kb" -gt "$after_kb" ]; then
            echo "  Space freed: $(human_kb $((before_kb - after_kb)))"
        fi
    fi
}

# Parse command-line arguments
while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run|-n)
            DRY_RUN=1
            shift
            ;;
        --yes|-y)
            AUTO_YES=1
            shift
            ;;
        --days|-d)
            if [ "$#" -lt 2 ]; then
                echo "Error: $1 requires a non-negative integer argument." >&2
                exit 1
            fi
            case "$2" in
                ''|*[!0-9]*)
                    echo "Error: --days must be a non-negative integer (got '$2')." >&2
                    exit 1
                    ;;
            esac
            DAYS="$2"
            shift 2
            ;;
        --days=*)
            val="${1#*=}"
            case "$val" in
                ''|*[!0-9]*)
                    echo "Error: --days must be a non-negative integer (got '$val')." >&2
                    exit 1
                    ;;
            esac
            DAYS="$val"
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            echo "Run '$(basename "$0") --help' for usage information." >&2
            exit 1
            ;;
    esac
done

echo "========================================"
echo "  Cross Platform Cleaner (Linux)"
echo "========================================"
if [ "$DRY_RUN" -eq 1 ]; then
    echo "[DRY RUN] No files or folders will be deleted."
fi
echo "Age filter: files older than $DAYS day(s)"
echo

# Avoid wiping root's cache or broad /tmp files accidentally via sudo
SKIP_CACHE=0
if [ "$CURRENT_UID" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then
    echo "[WARNING] Detected sudo (invoked by '$SUDO_USER')."
    echo "          Run this script WITHOUT sudo so it cleans your own cache safely."
    echo "          Skipping user cache cleanup."
    echo
    SKIP_CACHE=1
fi

CACHE_DIR="${XDG_CACHE_HOME:-}"
if [ -z "$CACHE_DIR" ] && [ -n "${HOME:-}" ]; then
    CACHE_DIR="$HOME/.cache"
fi

echo "Targets:"
echo "  - /tmp (files owned by $(id -un))"
if [ "$SKIP_CACHE" -eq 0 ]; then
    echo "  - ${CACHE_DIR:-<cache dir unset>}"
else
    echo "  - user cache (skipped under sudo)"
fi
echo

if [ "$AUTO_YES" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    read -r -p "Proceed with cleanup? [y/N] " reply
    case "$reply" in
        [yY]|[yY][eE][sS]) ;;
        *)
            echo "Cleanup cancelled."
            exit 0
            ;;
    esac
    echo
fi

clean_target "/tmp" 1 "System temp"

if [ "$SKIP_CACHE" -eq 0 ]; then
    clean_target "$CACHE_DIR" 0 "User cache"
fi

echo
if [ "$DRY_RUN" -eq 1 ]; then
    echo "Dry run complete. No files were deleted."
else
    echo "Cleanup complete!"
fi
