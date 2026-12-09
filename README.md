# dr (dotrun)

Cross-platform (macOS & Ubuntu) dotfiles, shell helpers, and bootstrap scripts packaged as a [DotRun](https://github.com/astielau-tm/dr) collection (`dotrun.collection.yml`). All scripts are designed to be **idempotent** and safe to re-run.

Once `helpers/init.zsh` is sourced, `$DOTRUN/scripts` is on your `PATH`, so all commands (`dot-doctor`, `dot-sync`, `dot-clean-backups`, `dot-uninstall`, `dot-bench`, `dot-export`, `dot-import`, `dot-release`, `hosts-sync`, `ssh-init-keys`, `ssh-rotate-keys`, `ssh-fix-perms`, `macos-touchid-sudo`, `macos-secretive`) can be run directly from anywhere (or invoked via `dr <script>`).

### Registering this collection with `dr`

If `dr` is not installed yet, `./scripts/setup.sh --dr` (or the interactive wizard) installs it. To register this collection with `dr`:

```bash
dr -col add https://github.com/astielau-tm/dr
```

## Structure

- `bootstrap.sh` — Remote bootstrapper (installs `dr`, registers collection via `dr -col add`, runs `scripts/setup.sh`)
- `scripts/` — Setup, installation, maintenance, and diagnostic scripts (see [scripts/README.md](scripts/README.md)):
  - `setup.sh` — Interactive setup wizard or inline CLI orchestrator
  - `install.sh` — Idempotent config linker, `{host}`/`{username}` template renderer, and conflict resolver
  - `bootstrap-ubuntu.sh` — Ubuntu packages, Neovim, Starship, and zsh handoff
  - `ssh-init-keys` / `ssh-rotate-keys` / `ssh-fix-perms` — Key generation (`ed25519` or YubiKey `ed25519-sk`), archival rotation, and permission hardening
  - `macos-touchid-sudo` — Opt-in macOS Touch ID for `sudo` via `/etc/pam.d/sudo_local`
  - `dot-doctor` — Verifies SSH agent/perms, keys/age, Git URLs, Mise vs. system shadowing (`--fix`), screen-lock, and Neovim deps
  - `dot-sync` / `dot-clean-backups` / `dot-uninstall` / `dot-bench` — Sync, backup cleanup, clean rollback, and Zsh startup benchmark
  - `hosts-sync` — Idempotently syncs or removes the `# BEGIN DOTRUN` block in `/etc/hosts`
- `helpers/` — Zsh init, `compinit` caching, completions, git helpers, and OS hooks (see [helpers/README.md](helpers/README.md))
- `aliases/` — Shared and OS-specific Zsh aliases (see [aliases/README.md](aliases/README.md))
- `configs/` — Configs for Git, SSH, Neovim, Starship, TUIOS, Mise, Hosts, and iTerm2 (see [configs/README.md](configs/README.md))
- `.githooks/` — Opt-in local `pre-commit` guardrail (private-key scan, `bash -n`/`shellcheck`, `zsh -n`, `bats`)
- `tests/` — Automated `bats` test suite (`bats tests/`, 29 isolated tests)

## Remote Install (No Manual Clone)

`bootstrap.sh` installs `dr` if missing, registers the collection via `dr -col add`, and runs `scripts/setup.sh`:

**With process substitution:**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/astielau-tm/dr/main/bootstrap.sh)
# or using GitHub CLI (gh)
bash <(gh api repos/astielau-tm/dr/contents/bootstrap.sh -H "Accept: application/vnd.github.raw")
```

**Without process substitution:**

```bash
tmp="$(mktemp)" && curl -fsSL https://raw.githubusercontent.com/astielau-tm/dr/main/bootstrap.sh -o "$tmp" && bash "$tmp" && rm -f "$tmp"

# Pass setup.sh flags (e.g. --all or --configs --host my-host.local):
tmp="$(mktemp)" && curl -fsSL https://raw.githubusercontent.com/astielau-tm/dr/main/bootstrap.sh -o "$tmp" && bash "$tmp" --configs --host my-host.local && rm -f "$tmp"
```

## Interactive Wizard vs. Inline CLI

### 1. Interactive Wizard

Run `setup.sh` with no arguments to step through each component with `[y/N]` prompts:

```bash
./scripts/setup.sh
```

### 2. Inline / Non-Interactive

Pass flags to `setup.sh` (or call `install.sh` directly) for one-line automated setup:

```bash
# Full setup with placeholders and SSH key generation
./scripts/setup.sh --all --host my-desktop.local --user myuser --email you@example.com

# Core configs + rendered hosts + Mise profiles
./scripts/install.sh --with-hosts --host my-desktop.local --mise-profile langs --mise-profile k8s
```

**`setup.sh` flags:** `--all`, `--dr`, `--register`, `--ubuntu`, `--mac`, `--configs`, `--ssh`, `--with-ssh-os`, `--with-hosts`, `--apply-hosts`, `--mise-profile <name>`, `--overlay <dir>`, `--conflict <mode>`, `-n`/`--dry-run`, `--touchid`, `--secretive`, `--zsh-plugins`, `--hooks`, `--host <host>`, `--user <username>`, `--email <email>`.

## Opt-In Components & Placeholders

System-level and optional configurations are opt-in and never modify tracked template files in-place:

- `--with-ssh-os` — Renders `configs/ssh/config.<os>` to `~/.ssh/config.os` (`chmod 600`), substituting `{host}` and `{username}`.
- `--with-hosts` — Renders `configs/hosts/entries.common` + `entries.<os>` to `~/.config/dotrun/hosts.rendered`, substituting `{host}`.
- `--apply-hosts` — Applies the rendered entries to `/etc/hosts` via `hosts-sync` (manages `# BEGIN DOTRUN` .. `# END DOTRUN`, backs up to `/etc/hosts.dotrun.bak`, requires `sudo`).
- `--mise-profile <name>` — Links `configs/mise/profiles/<name>.toml` → `~/.config/mise/config.<name>.toml` (e.g., `langs`, `k8s`).
- `--touchid` — (`setup.sh`) Enables macOS Touch ID for `sudo` via `/etc/pam.d/sudo_local`.
- `--hooks` — (`setup.sh`) Enables `.githooks/pre-commit` (`git config core.hooksPath .githooks`).
- `--no-zsh` — (`install.sh`) Skips appending the `helpers/init.zsh` loader to `~/.zshrc`.
- `DOTRUN_SSH_AUTO_UNLOCK=1` — Set in `~/.drrc` to automatically prompt for `~/.ssh/id_ed25519_sign` on interactive Ubuntu shell startup.
- `DOTRUN_IDLE_TIMEOUT=1` — Set in `~/.drrc` to enable a shell idle timeout (`TMOUT`, default `900` seconds / 15 minutes; override with `DOTRUN_TMOUT`).

Environment variables `DOTRUN_HOST`, `DOTRUN_USERNAME`, and `DOTRUN_EMAIL` can be used in place of `--host`, `--user`, and `--email`.

## Security Model

- **Push / Auth Key (`~/.ssh/id_ed25519`)**: Kept out of `ssh-agent` (`AddKeysToAgent no` globally in `configs/ssh/config`).
- **Commit Signing Key (`~/.ssh/id_ed25519_sign`)**: Loaded into `ssh-agent` with a 12-hour max lifetime (`sign-unlock` / `sign-lock` / `keys`).
- **No indefinite Keychain/Agent caching**: `config.mac` sets `AddKeysToAgent 12h` and `UseKeychain no`, and Ubuntu `ssh-agent` is started with `-t 12h`.
- **YubiKey (`ed25519-sk`)**: Pass `--auth-sk` (recommended for SSH/push) or `--sk` and `--verify-required` to `scripts/ssh-init-keys` for hardware-backed FIDO2 MFA keys.
- **macOS Touch ID for `sudo`**: Opt in via `./scripts/macos-touchid-sudo` (or `--touchid` in `setup.sh`) to enable `pam_tid.so` in `/etc/pam.d/sudo_local` (persists across macOS updates; uses `pam_reattach` if installed).
- **Local Overrides & Conflict Resolution**: Personal Git identity goes in `~/.gitconfig.local`, local SSH overrides in `~/.ssh/config.local`, and local Mise tools in `~/.config/mise/config.local.toml` (never tracked). `install.sh` diffs existing configs and resolves Mise, Git, SSH, and Neovim conflicts per-tool/per-key/per-Host/per-file without losing existing settings.
- **Verification**: Run `dot-doctor` (or `dot-doctor --fix` to resolve Mise/system shadowing) and `git-test-sign` to validate your setup.

## Post-Install Guide

1. **Configure Git identity (`~/.gitconfig.local`)**:
   If you already had a `~/.gitconfig`, `install.sh` automatically migrates existing keys into `~/.gitconfig.local` (and migrates `~/.ssh/config` → `~/.ssh/config.local` and Mise tools → `~/.config/mise/config.local.toml`). Otherwise, edit `~/.gitconfig.local`:
   ```ini
   [user]
     name = Your Name
     email = you@example.com
     signingkey = ~/.ssh/id_ed25519_sign.pub
   ```
2. **Upload SSH keys to GitHub / internal Git / Phabricator**:
   - **GitHub** (*Settings → SSH and GPG keys*): upload `~/.ssh/id_ed25519.pub` as an **Authentication Key**, and `~/.ssh/id_ed25519_sign.pub` as a **Signing Key**.
   - **Internal Git / Phabricator**: upload `~/.ssh/id_ed25519.pub` in your SSH Public Keys settings.
3. **Verify SSH, agent isolation, and commit signing**:
   `ssh-init-keys` populates `~/.ssh/allowed_signers` (`gpg.ssh.allowedSignersFile`) so local signature verification works:
   ```bash
   dot-doctor
   gh-whoami github.com        # or your SSH host alias
   sign-unlock                 # loads signing key into ssh-agent (12h max)
   git-test-sign               # creates & rolls back an empty signed test commit
   ```
4. **Install Mise tools & Neovim plugins**:
   - Run `mise install` to install the tools in `configs/mise/config.toml` (`bat`, `btop`, `delta`, `direnv`, `eza`, `fd`, `fzf`, `gh`, `jq`, `lazygit`, `neovim`, `ripgrep`, `starship`, `yq`, `zoxide`).
   - Launch `nvim` once so `lazy.nvim` installs plugins.
5. **Optional machine-local hooks (`~/.drrc`)**:
   - Add `export DOTRUN_SSH_AUTO_UNLOCK=1` or `export DOTRUN_IDLE_TIMEOUT=1` if desired.

## Caveats & Disclaimers

- **Git signing is enabled by default**: `configs/git/.gitconfig` sets `commit.gpgsign = true` and `tag.gpgsign = true` (`gpg.format = ssh`). Commits and tags will fail until you set `user.name`, `user.email`, and `user.signingkey` in `~/.gitconfig.local` and unlock your signing key (`sign-unlock`).
- **Backups**: `install.sh` moves existing non-symlinked dotfiles to `<target>.bak` (or `<target>.bak.<timestamp>` if `.bak` already exists) before linking. Review diffs or run `dot-clean-backups --dry-run` before cleaning up.
- **Privileged / remote actions**: `bootstrap-ubuntu.sh` uses `sudo` and downloads Neovim/Starship from upstream releases (`github.com`, `starship.rs`). `hosts-sync` / `--apply-hosts` uses `sudo` and manages only the `# BEGIN DOTRUN` .. `# END DOTRUN` block in `/etc/hosts` (creating `/etc/hosts.dotrun.bak`).
- **OS templates**: `--with-ssh-os` and `--with-hosts` are opt-in and render `configs/ssh/config.<os>` and `configs/hosts/entries.*` without modifying tracked files.
- **Ubuntu `SSH_AUTH_SOCK`**: `helpers/ssh-agent.ubuntu.zsh` pins `SSH_AUTH_SOCK` to `~/.ssh/agent.sock` for persistence across TUIOS panes/reconnects, which overrides any forwarded `ssh -A` agent socket.
- **macOS assumptions**: `configs/ssh/config.mac` (`UseKeychain no`, `AddKeysToAgent 12h`) and `configs/git/.gitconfig.mac` (`osxkeychain`) target macOS; `helpers/plugins.mac.zsh` prefers `fzf --zsh` and falls back to `/opt/homebrew` plugin paths if present.
