# scripts/

Executable setup, installation, maintenance, and diagnostic scripts (added to `PATH` by `helpers/init.zsh`, or run via `dr <script>`). Every script supports `-h` / `--help`.

| Script | Purpose | Key Flags / Env Vars |
| --- | --- | --- |
| `setup.sh` | Interactive wizard (no args) or inline CLI orchestrator | `--all`, `--dr`, `--register`, `--ubuntu`, `--mac`, `--configs`, `--ssh`, `--with-ssh-os`, `--with-hosts`, `--apply-hosts`, `--mise-profile`, `--overlay`, `--conflict`, `-n`/`--dry-run`, `--touchid`, `--zsh-plugins`, `--hooks`, `--host`, `--user`, `--email` |
| `install.sh` | Idempotent config linker & `{host}`/`{username}` template renderer | `--host`, `--user`, `--with-ssh-os`, `--with-hosts`, `--apply-hosts`, `--mise-profile`, `--overlay`, `--conflict`, `-n`/`--dry-run`, `--no-zsh`, `DOTRUN_HOST`, `DOTRUN_USERNAME` |
| `bootstrap-ubuntu.sh` | Installs Ubuntu base `apt` packages, Neovim, Starship, and `~/.bashrc` → `zsh` handoff | — |
| `bootstrap-mac.sh` | Brew-free macOS bootstrap (Xcode CLT check, Mise, and `~/.local/share/zsh` plugins) | — |
| `ssh-init-keys` | Generates passphrase-protected auth & signing keys (`ed25519` or YubiKey `ed25519-sk`) | `--auth-sk`, `--sign-sk`, `--sk`, `--verify-required`, `--auth-key`, `--sign-key`, `DOTRUN_SSH_AUTH_KEY`, `DOTRUN_SSH_SIGN_KEY`, `DOTRUN_EMAIL` |
| `ssh-rotate-keys` | Archives old SSH keys to `~/.ssh/archive/` and generates replacements | `--auth`, `--sign`, `-n`/`--dry-run`, `-y`/`--yes` |
| `macos-touchid-sudo` | Opt-in macOS Touch ID for `sudo` via `/etc/pam.d/sudo_local` (with `pam_reattach` if present) | `-n`/`--dry-run` |
| `macos-secretive` | Opt-in macOS Secretive (`IdentityAgent` for SSH auth/push only, no Homebrew) | `-n`/`--dry-run` |
| `ssh-fix-perms` | Hardens `~/.ssh` (`700`), configs/private keys (`600`), and `*.pub` (`644`) | — |
| `dot-doctor` | Checks SSH agent/perms, keys/age, Git URLs, Mise shadowing, screen-lock, and Neovim deps | `--fix`, `--nvim`, `DOTRUN_SSH_AUTH_KEY` |
| `dot-sync` | Pulls updates, updates `dr` collection (if registered), re-links configs, and applies TUIOS | `--no-install`, `-n`/`--dry-run` |
| `dot-clean-backups` | Lists and safely removes `*.bak` / `*.bak.*` at dotrun target paths | `-n`/`--dry-run`, `-y`/`--yes` |
| `dot-uninstall` | Removes dotrun symlinks & `~/.zshrc` hook, and optionally restores backups | `--restore-backups`, `-n`/`--dry-run`, `-y`/`--yes` |
| `dot-bench` | Benchmarks interactive Zsh startup latency across N runs | `-n <runs>` |
| `dot-release` | Bumps `dotrun.collection.yml` & `CHANGELOG.md`, runs checks, and creates signed `vX.Y.Z` tag | `-n`/`--dry-run` |
| `dot-export` | Exports local override files to an encrypted `age`/`gpg` archive | `-o <file>`, `-n`/`--dry-run` |
| `dot-import` | Restores local override files from an encrypted `dot-export` archive | `-n`/`--dry-run`, `-y`/`--yes` |
| `hosts-sync` | Idempotently syncs or removes `# BEGIN DOTRUN` block in `/etc/hosts` (substitutes `{host}`) | `--host`, `--remove`, `-n`/`--dry-run`, `DOTRUN_HOST` |
