#!/usr/bin/env bash
set -euo pipefail

# Runs via postAttachCommand, deliberately *after* VS Code's copyGitConfig step,
# which only copies the host's ~/.gitconfig if the container doesn't already have one.
# Writing git config in postCreateCommand (which runs earlier) would create the file
# first and block that copy, silently dropping the host's user.name/user.email.

workspace="/workspaces/race-planner"

# Pull in shared git settings (editor, line endings, diff tool, etc.)
git config --global include.path "${workspace}/.devcontainer/config/git/gitconfig"

# SSH commit signing: uses whichever ED25519 key the forwarded SSH agent offers
if ssh-add -L 2>/dev/null | grep -q ssh-ed25519; then
  ED25519_KEY=$(ssh-add -L | grep ssh-ed25519 | head -1)
  git config --global gpg.format ssh
  git config --global user.signingkey "key::${ED25519_KEY}"
  git config --global commit.gpgsign true
fi

# Trust the workspace: required on WSL/bind mounts where the repo is root-owned.
# git config --global can fail when ~/.gitconfig is bind-mounted (EBUSY); append directly.
# containerWorkspaceFolder is not set in postAttachCommand's env, so fall back to the path.
containerWorkspaceFolder="${containerWorkspaceFolder:-${workspace}}"
if [ -n "${containerWorkspaceFolder}" ]; then
  if ! git config --global --get-all safe.directory 2>/dev/null | grep -Fxq "${containerWorkspaceFolder}"; then
    if ! git config --global --add safe.directory "${containerWorkspaceFolder}" 2>/dev/null; then
      gitconfig="${HOME}/.gitconfig"
      if ! grep -qF "directory = ${containerWorkspaceFolder}" "${gitconfig}" 2>/dev/null; then
        if ! grep -q '^\[safe\]' "${gitconfig}" 2>/dev/null; then
          printf '\n[safe]\n' >> "${gitconfig}"
        fi
        printf '\tdirectory = %s\n' "${containerWorkspaceFolder}" >> "${gitconfig}"
      fi
    fi
  fi
fi
