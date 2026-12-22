#!/usr/bin/env bash
set -euo pipefail

# Local env file for Rails and other app secrets (not committed)
if [ ! -f .env ] && [ -f .env.example ]; then
  cp .env.example .env
fi

# Fix ownership of bind-mounted config dirs (host-created dirs are often root-owned inside the container)
sudo chown -R vscode:vscode ~/.claude
sudo chown -R vscode:vscode ~/.config/ccstatusline
if [ -f ~/.gitconfig ]; then
  sudo chown vscode:vscode ~/.gitconfig
fi

# SSH config: add keys from the forwarded agent when talking to GitHub
mkdir -p ~/.ssh && chmod 700 ~/.ssh
cat > ~/.ssh/config <<'EOF'
Host github.com
    AddKeysToAgent yes
EOF
chmod 600 ~/.ssh/config

# NOTE: git identity/signing/safe-directory config lives in post-attach.sh, not here.
# copyGitConfig only copies the host's ~/.gitconfig if none exists in the container yet,
# and it runs after postCreateCommand but before postAttachCommand, so any git config
# writes here would create the file first and silently block the host identity copy.

# Claude Code native installer (stable channel): lives in ~/.local/bin, so `claude update` works without root
curl -fsSL https://claude.ai/install.sh | bash -s stable
export PATH="$HOME/.local/bin:$PATH"

# Claude plugins (non-fatal: may already be installed, or the network may blip)
claude plugin marketplace add anthropics/claude-plugins-official || true
claude plugin install ruby-lsp@claude-plugins-official || true
claude plugin install frontend-design@claude-plugins-official || true

claude plugin marketplace add DietrichGebert/ponytail || true
claude plugin install ponytail@ponytail || true

# ccstatusline for the Claude Code status bar
npm install -g ccstatusline

# Rails app setup: gems, database prepare (create, migrate, seed on first create)
if [ -f bin/setup ]; then
  bin/setup --skip-server
elif [ -f Gemfile ]; then
  bundle install
fi
