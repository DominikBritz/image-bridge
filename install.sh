#!/usr/bin/env bash
# Install the image-bridge skill for Claude Code (or any agent using ~/.claude/skills).
#
# Usage: ./install.sh [--provider gemini|gpt]
#
# Copies the skill into ~/.claude/skills/image-bridge/ and makes the wrappers
# executable. Safe to re-run (idempotent).

set -euo pipefail

default_provider=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --provider)
      if [[ $# -lt 2 ]]; then
        echo "install.sh: --provider needs a value (gemini or gpt)" >&2
        exit 2
      fi
      default_provider="$2"
      shift 2
      ;;
    --provider=*)
      default_provider="${1#--provider=}"
      shift
      ;;
    -h|--help)
      echo "usage: ./install.sh [--provider gemini|gpt]" >&2
      exit 0
      ;;
    *)
      echo "install.sh: unknown arg: $1" >&2
      exit 2
      ;;
  esac
done

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
src="$repo_root/skills/image-bridge"
dst="$HOME/.claude/skills/image-bridge"

if [[ ! -f "$src/SKILL.md" ]]; then
  echo "install.sh: could not find $src/SKILL.md — run this from the cloned repo." >&2
  exit 1
fi

mkdir -p "$HOME/.claude/skills"
rm -rf "$dst"
cp -R "$src" "$dst"
chmod +x "$dst/bin/image-gen" "$dst/bin/gpt-image-2"

if [[ -n "$default_provider" ]]; then
  case "$default_provider" in
    gemini|gpt)
      printf '%s\n' "$default_provider" > "$dst/provider"
      ;;
    *)
      echo "install.sh: unknown provider '$default_provider' (expected: gemini or gpt)" >&2
      exit 2
      ;;
  esac
fi

echo "✓ Installed image-bridge skill → $dst"
if [[ -f "$dst/provider" ]]; then
  echo "✓ Default provider set to: $(cat "$dst/provider")"
fi
if [[ -d "$HOME/.claude/skills/gpt-image-bridge" ]]; then
  echo "ℹ Legacy ~/.claude/skills/gpt-image-bridge still exists; remove it if you no longer need it."
fi

ready=0
echo ""
if command -v agy >/dev/null 2>&1; then
  echo "✓ agy CLI detected (Gemini / Nano Banana backend available)"
  ready=1
else
  echo "• agy CLI not found (optional — needed for --provider gemini / Nano Banana)"
fi

if command -v codex >/dev/null 2>&1; then
  if codex login status >/dev/null 2>&1; then
    echo "✓ codex CLI detected and logged in (GPT Image backend available)"
    ready=1
  else
    echo "⚠ codex CLI found, but not logged in. Run: codex login" >&2
  fi
else
  echo "• codex CLI not found (optional — needed for --provider gpt / GPT Image)"
fi

if [[ $ready -eq 0 ]]; then
  cat >&2 <<'EOF'

⚠  Neither agy nor a logged-in codex CLI was detected. Install at least one:

    Gemini (Nano Banana):  install Google Antigravity CLI ('agy') and run 'agy login'
    GPT Image:             brew install codex && codex login
EOF
  exit 0
fi

echo ""
echo "Test it:"
echo "  ~/.claude/skills/image-bridge/bin/image-gen \"a red balloon on a blue sky\" /tmp/test.png"
