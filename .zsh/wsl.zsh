# Claude Code runs git without a terminal, so it can't ask for the passphrase; a git command fails when the agent is still empty (the first time after each WSL boot).
claude() { ssh-add -l >/dev/null 2>&1 || ssh-add; command claude "$@" }

agy() { ssh-add -l >/dev/null 2>&1 || ssh-add; command agy "$@" }
