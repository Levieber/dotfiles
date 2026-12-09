<!-- scratchpad:start -->

## Scratchpad

I keep a personal scratchpad shared between me and my agents (PWA + `pad` CLI + API; repo: /home/levieber/software-development/my-scratchpad).

- Use the `scratchpad_*` MCP tools (fallback: `pad` CLI) — see the `scratchpad` skill for conventions.
- Search it before asking me to repeat context. When I say "remember"/"note this", save it there and tell me the note title.
- On long multi-step tasks, keep a progress log note (tag `log`) and append to it.
- Never delete notes unless I ask, and never put secrets in them.

<!-- scratchpad:end -->

## Terminal Sandbox (Antigravity only)

This section is for Antigravity, whose terminal tool has a `BypassSandbox` option. Other agents can skip it.

When running commands on this machine, skip the initial sandboxed attempt and use `BypassSandbox: true` directly for:
- `gh` CLI commands (needs `~/.config/gh` auth and GitHub network access)
- `git` remote/network commands such as `git push`, `git fetch`, `git ls-remote`, and `bun run pr:assets` (sandbox blocks network and triggers an SSH config ownership error on `/etc/ssh/ssh_config.d/20-systemd-ssh-proxy.conf`)
- Chrome/Playwright scripts (e.g. `scripts/screenshots.ts`, `bun run test:e2e`) when Chrome is not mounted in the sandbox
