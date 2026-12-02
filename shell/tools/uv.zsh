# =====================================================================
# TOOL MODULE: UV
# =====================================================================

if ! command -v uv >/dev/null 2>&1; then
    return 0
fi

if uv generate-shell-completion zsh >/dev/null 2>&1; then
    eval "$(uv generate-shell-completion zsh)"
fi
