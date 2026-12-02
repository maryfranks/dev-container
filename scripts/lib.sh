#!/usr/bin/env bash
# Shared shell helpers sourced by bootstrap.sh, scripts/symlinks.sh, and scripts/agents.sh.

expand_path() {
    local expanded
    case "$1" in
        "~") expanded="$HOME" ;;
        "~/"*) expanded="$HOME/${1:2}" ;;
        *) expanded="$1" ;;
    esac
    while [[ "$expanded" != "/" && "$expanded" == */ ]]; do
        expanded="${expanded%/}"
    done
    printf '%s\n' "$expanded"
}

make_backup_path() {
    local stamp candidate counter=1
    stamp="$(date +%Y%m%d%H%M%S)"
    candidate="${1}.bak.${stamp}"
    while [[ -e "$candidate" || -L "$candidate" ]]; do
        candidate="${1}.bak.${stamp}.${counter}"
        counter=$((counter + 1))
    done
    printf '%s\n' "$candidate"
}

safe_link() {
    local resolved_src dst backup_path
    resolved_src="$(readlink -f "$1")"
    dst="$2"
    mkdir -p "$(dirname "$dst")"

    if [[ -L "$dst" && -e "$dst" && "$(readlink -f "$dst")" == "$resolved_src" ]]; then
        echo "[ok]     $dst -> $resolved_src"
        return 0
    fi
    if [[ -e "$dst" || -L "$dst" ]]; then
        backup_path="$(make_backup_path "$dst")"
        mv "$dst" "$backup_path"
        echo "[backup] $dst -> $backup_path"
    fi
    ln -s "$resolved_src" "$dst"
    echo "[link]   $dst -> $resolved_src"
}

github_https_url() {
    case "$1" in
        git@github.com:*) printf 'https://github.com/%s\n' "${1#git@github.com:}" ;;
        ssh://git@github.com/*) printf 'https://github.com/%s\n' "${1#ssh://git@github.com/}" ;;
        *) return 1 ;;
    esac
}

sync_git_repo() {
    local repo_url="$1" dest_dir="$2" https_url=""
    if [[ -d "$dest_dir/.git" ]]; then
        if git -C "$dest_dir" pull --ff-only >/dev/null 2>&1; then
            echo "[git]    Updated $dest_dir"
        else
            echo "[warn]   Could not fast-forward pull $dest_dir; continuing with existing checkout." >&2
        fi
        return 0
    fi
    if [[ -e "$dest_dir" || -L "$dest_dir" ]]; then
        if [[ -d "$dest_dir" && -z "$(ls -A "$dest_dir")" ]]; then
            rmdir "$dest_dir"
        else
            echo "Error: Destination '$dest_dir' already exists and is not a git repository for '$repo_url'." >&2
            exit 1
        fi
    fi
    mkdir -p "$(dirname "$dest_dir")"
    if git clone "$repo_url" "$dest_dir"; then
        echo "[git]    Cloned $repo_url -> $dest_dir"
        return 0
    fi
    if https_url="$(github_https_url "$repo_url")"; then
        echo "[warn]   SSH clone failed for $repo_url; falling back to HTTPS clone and restoring SSH remote." >&2
        if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
            gh auth setup-git >/dev/null 2>&1 || true
        fi
        git clone "$https_url" "$dest_dir"
        git -C "$dest_dir" remote set-url origin "$repo_url"
        echo "[git]    Cloned $https_url -> $dest_dir (origin set to $repo_url)"
        return 0
    fi
    return 1
}
