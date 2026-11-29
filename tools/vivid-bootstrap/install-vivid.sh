#!/usr/bin/env bash
# VIVID one-command recovery / bootstrap for a fresh Claude Code cloud session.
#
# Why this exists:
#   Cloud sessions run in an ephemeral container. The VIVID skill installs to
#   ~/.claude/skills/vivid and a venv at ~/.local/share/vivid/venv, both on the
#   container's writable disk, which is wiped when the session ends. This script
#   lives in git (the only thing that survives) so any new session can restore
#   VIVID in one command. No paid API and no OpenRouter key are needed for the
#   media/edit/verify tools; only the managed `vivid worker` mode needs a key,
#   and this script does NOT use it.
#
# Usage (from anywhere):
#   bash tools/vivid-bootstrap/install-vivid.sh
#
# Env overrides:
#   VIVID_REPO   git URL          (default: https://github.com/yuwenhan07/VIVID.git)
#   VIVID_REF    branch/tag/commit to pin (default: default branch)
#   VIVID_AGENT  claude | codex   (default: claude)
#   VIVID_SRC    clone dir        (default: ~/.local/share/vivid/src)
set -euo pipefail

VIVID_REPO="${VIVID_REPO:-https://github.com/yuwenhan07/VIVID.git}"
VIVID_REF="${VIVID_REF:-}"
VIVID_AGENT="${VIVID_AGENT:-claude}"
VIVID_SRC="${VIVID_SRC:-$HOME/.local/share/vivid/src}"
VIVID_BIN="$HOME/.local/share/vivid/venv/bin"

log() { printf '\033[1;36m[vivid-bootstrap]\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[vivid-bootstrap] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# 1. Preconditions: Python >=3.11, ffmpeg, ffprobe.
command -v git >/dev/null 2>&1 || die "git not found."
ok_py=""
for c in python3 python3.13 python3.12 python3.11; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(sys.version_info < (3,11))' 2>/dev/null; then
    ok_py="$c"; break
  fi
done
[ -n "$ok_py" ] || die "Python 3.11+ is required but not found."
command -v ffmpeg  >/dev/null 2>&1 || die "ffmpeg not found on PATH."
command -v ffprobe >/dev/null 2>&1 || die "ffprobe not found on PATH."
log "Python: $("$ok_py" --version 2>&1) | ffmpeg: $(ffmpeg -version 2>&1 | head -1)"

# 2. Fetch VIVID source (clone once, update on reruns).
if [ -d "$VIVID_SRC/.git" ]; then
  log "Updating existing clone at $VIVID_SRC"
  git -C "$VIVID_SRC" fetch --depth 1 origin >/dev/null 2>&1 || true
  [ -n "$VIVID_REF" ] && git -C "$VIVID_SRC" checkout -q "$VIVID_REF" || git -C "$VIVID_SRC" pull -q || true
else
  log "Cloning $VIVID_REPO -> $VIVID_SRC"
  mkdir -p "$(dirname "$VIVID_SRC")"
  if [ -n "$VIVID_REF" ]; then
    git clone "$VIVID_REPO" "$VIVID_SRC"
    git -C "$VIVID_SRC" checkout -q "$VIVID_REF"
  else
    git clone --depth 1 "$VIVID_REPO" "$VIVID_SRC"
  fi
fi

# 3. Run VIVID's own installer (creates venv + copies SKILL.md for the agent).
log "Running official installer: skills/install.sh $VIVID_AGENT"
( cd "$VIVID_SRC" && bash skills/install.sh "$VIVID_AGENT" )

# 4. Environment check.
VV="$VIVID_BIN/vivid"
[ -x "$VV" ] || die "vivid binary missing at $VV after install."
log "vivid doctor --backend $VIVID_AGENT:"
"$VV" doctor --backend "$VIVID_AGENT" || die "vivid doctor reported not-ok."

cat <<EOF

[vivid-bootstrap] Done.
  - Skill file : $HOME/.claude/skills/vivid/SKILL.md
  - CLI        : $VV
  - PATH hint  : export PATH="$VIVID_BIN:\$PATH"   # so 'vivid' is callable directly
  - Restart the Claude Code session (or it may already be registered) and use /vivid.
  - Media/edit/verify tools need NO OpenRouter key. Do NOT run 'vivid worker' (managed/paid mode).
EOF
