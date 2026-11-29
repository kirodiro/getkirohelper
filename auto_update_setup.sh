#!/usr/bin/env bash
# Kiros helper: automatic bot updates from the private GitHub repo kirodiro/kiro-bot.
# Run once on the bot's server, as the normal user (not sudo):
#   curl -fsSL https://getkirohelper.com/auto_update_setup.sh -o au.sh && bash au.sh
# It makes a read-only key that can only download that one repo, waits while you add the key on GitHub,
# downloads the repo and switches on the updater (a check once a minute). It never reads or sends config.json.
set -euo pipefail
REPO="${KIRO_REPO:-git@github.com:kirodiro/kiro-bot.git}"
KEYS_URL="https://github.com/kirodiro/kiro-bot/settings/keys/new"
BOT_DIR="${KIROS_DIR:-$HOME/kiros}"
CODE_DIR="${KIROS_CODE:-$HOME/kiro-bot}"
KEY="$HOME/.ssh/kiro_bot_deploy"
GH_HOSTKEY="github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl"   # GitHub's published host key

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user (ubuntu), without sudo."; exit 1; }
[ -f "$BOT_DIR/kalshi15_bot.py" ] || { echo "Can't find $BOT_DIR/kalshi15_bot.py. Run this on the bot's server."; exit 1; }
command -v git >/dev/null || { say "Installing git..."; sudo apt-get update -qq && sudo apt-get install -y -qq git >/dev/null; }

mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/known_hosts" && chmod 600 "$HOME/.ssh/known_hosts"
grep -qF "$GH_HOSTKEY" "$HOME/.ssh/known_hosts" || echo "$GH_HOSTKEY" >> "$HOME/.ssh/known_hosts"
[ -f "$KEY" ] || ssh-keygen -t ed25519 -N "" -C "kiros-server-$(hostname)" -f "$KEY" -q
export GIT_SSH_COMMAND="ssh -i $KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes"

while ! git ls-remote "$REPO" >/dev/null 2>&1; do
  say "Step 1 of 2: add this server's key on GitHub"
  echo "1. Open: $KEYS_URL"
  echo "2. Title: kiros server"
  echo "3. Key: copy this whole line"
  echo
  cat "$KEY.pub"
  echo
  echo "4. Leave 'Allow write access' unticked and tap 'Add key'."
  echo
  read -r -p "Press Enter here once it's added... " _
done
say "GitHub key works."

if [ -d "$CODE_DIR/.git" ]; then
  git -C "$CODE_DIR" fetch -q origin main && git -C "$CODE_DIR" reset -q --hard origin/main
else
  git clone -q "$REPO" "$CODE_DIR"
fi
git -C "$CODE_DIR" config core.sshCommand "$GIT_SSH_COMMAND"

say "Step 2 of 2: switching on automatic updates"
KIROS_DIR="$BOT_DIR" bash "$CODE_DIR/deploy/install.sh"
