# Changelog

All notable changes to this DotRun collection are documented in this file.

## [0.3.4] - 2026-12-09

### Changed
- feat: semantic SSH/TUIOS merges, Ctrl+C-safe link diff, and KUBECONFIG

## [0.3.3] - 2026-12-09

### Changed
- fix: avoid SC2337 pipefail race with grep -q across scripts
- feat: dynamic MISE_ENV, --mise-profile all, and setup next-steps

## [0.3.2] - 2026-12-09

### Changed
- test: include bash/date/chmod in no-enc-bin so dot-export runs without BW01

## [0.3.1] - 2026-12-09

### Changed
- Release v0.3.1

## [0.3.0] - 2026-12-09

### Added
- **Encrypted Local-State Backup**: `scripts/dot-export` and `scripts/dot-import` (`age` or `gpg --symmetric` with tar-slip path validation).
- **Release & Dependency Automation**: `scripts/dot-release`, `.github/workflows/release.yml`, `.github/dependabot.yml`, and `stylua.toml`.
- **Multi-Identity Git**: Documented `[includeIf]` pattern in `configs/README.md`.
- **Doctor & README Sync**: Secretive socket status check in `dot-doctor` and updated `README.md` for all v0.2.0/v0.3.0 scripts and flags.

## [0.2.0] - 2026-12-09

### Added
- **macOS Brew-Free Support**: `scripts/bootstrap-mac.sh` (`--mac`), `scripts/macos-secretive` (`--secretive`, `IdentityAgent` for SSH/push only), and `--zsh-plugins` (`~/.local/share/zsh/`).
- **Private Overlays & Dry-Run**: `install.sh --overlay <dir>`, `install.sh --dry-run` / `--conflict <ask|dotrun|existing>`, and `~/.config/dotrun/hosts.local` support in `hosts-sync` & `install.sh`.
- **Observability & Performance**: `helpers/init.zsh` `*.zwc` auto-compilation, `dot-bench` min/avg/max summary, `dot-doctor` permission/placeholder/`--nvim`/`mise ls --missing` checks, and `dot-uninstall` rendered-file cleanup & preserved-overrides summary.
- **CI & Linting**: `.github/workflows/test.yml` (`ubuntu-latest` + `macos-latest`) and strict `shellcheck -S warning` enforcement; 39 `bats` tests.

## [0.1.0] - 2026-12-09

### Added
- **Setup & Installation**: `bootstrap.sh`, `scripts/setup.sh` (interactive wizard + inline CLI), and `scripts/install.sh` (`--dry-run`, `--conflict`, `--with-ssh-os`, `--with-hosts`, `--apply-hosts`, `--mise-profile`, `{host}`/`{username}` template rendering).
- **Fine-grained Conflict Resolution**: Per-tool Mise merging (`config.local.toml`), per-key Git merging (`~/.gitconfig.local`), per-`Host` SSH merging (`~/.ssh/config.local`), and per-file Neovim linking.
- **Security & Compliance**: `scripts/ssh-init-keys` (passphrase-enforced `ed25519` and opt-in YubiKey `ed25519-sk`), `scripts/ssh-rotate-keys`, `scripts/ssh-fix-perms`, `scripts/macos-touchid-sudo`, 12-hour `ssh-agent` / `AddKeysToAgent` limits, `UseKeychain no`, `HashKnownHosts yes`, and opt-in `DOTRUN_IDLE_TIMEOUT`.
- **Diagnostics & Maintenance**: `scripts/dot-doctor` (`--fix`, `--nvim`, shadowing/version/package-manager detection, permission/key-age/placeholder/screen-lock checks), `scripts/dot-clean-backups`, `scripts/dot-uninstall`, `scripts/dot-sync`, `scripts/dot-bench`, and `scripts/hosts-sync` (`--remove`).
- **Zsh & Tooling**: `helpers/init.zsh`, `compinit.zsh`, `completions.zsh`, `git.zsh` (`git-test-sign`, `gh-whoami`), lazy `kubectl` completion, `fzf --zsh` with OS fallbacks, and non-Brew `--zsh-plugins` support.
- **Testing & CI**: 30+ `bats` tests in `tests/scripts.bats`, `.githooks/pre-commit`, and `.github/workflows/test.yml`.
