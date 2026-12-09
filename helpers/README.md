# helpers/

Zsh initialization and shell helpers, sourced automatically by `helpers/init.zsh`.

- `init.zsh` — Entrypoint sourced from `~/.zshrc`. Sets `DOTRUN`, `MISE_ENV` (`mac` or `ubuntu`), deduplicates `PATH` (`typeset -U path`), prepends `scripts/`, loads shared + OS-specific `*.zsh` files from `helpers/` and `aliases/`, and loads `zsh-syntax-highlighting` strictly last.
- `zsh-core.zsh` — Adds common user `PATH` directories (`krew`, `~/.local/bin`, `go/bin`, `.cargo/bin`, `/opt/nvim-*`), sets `EDITOR`/`VISUAL=nvim`, configures Zsh history, optional `DOTRUN_IDLE_TIMEOUT=1` (`TMOUT=900`), and guarded `kubectl`/`zoxide`/`starship`/`mise` init.
- `compinit.zsh` — Caches `.zcompdump` per `ZSH_VERSION` and `$fpath` and compiles it with `zcompile`.
- `completions.zsh` — Tab-completions for `setup.sh`, `install.sh`, `dot-doctor`, `dot-clean-backups`, `dot-uninstall`, `hosts-sync`, `ssh-init-keys`, `ssh-rotate-keys`, and `dot-bench`.
- `git.zsh` — Helper functions:
  - `git-test-sign`: Creates and rolls back an empty signed commit (`GIT_TERMINAL_PROMPT=0`) to verify non-interactive SSH signing.
  - `gh-whoami <host>`: Tests SSH authentication (`ssh -T git@<host>`).
- `plugins.mac.zsh` / `plugins.ubuntu.zsh` — Sources `fzf` key-bindings/completion and `zsh-autosuggestions`.
- `ssh-agent.ubuntu.zsh` — Maintains a persistent `ssh-agent` at `~/.ssh/agent.sock` with a 12-hour max key lifetime (`-t 12h`), and optionally auto-unlocks the signing key if `DOTRUN_SSH_AUTO_UNLOCK=1`.
