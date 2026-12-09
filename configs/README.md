# configs/

Application and system configurations managed by `scripts/install.sh`.

| Folder | Target | Mode | Notes |
| --- | --- | --- | --- |
| `git/` | `~/.gitconfig`, `~/.gitignore_global`, `~/.gitconfig.os` (macOS) | Symlink (core) | Personal identity goes in untracked `~/.gitconfig.local` |
| `ssh/` | `~/.ssh/config` (core); `~/.ssh/config.os` (opt-in `--with-ssh-os`) | Symlink / Rendered (`600`) | `config.mac` substitutes `{host}` & `{username}`; `UseKeychain no`, `AddKeysToAgent 12h` |
| `hosts/` | `~/.config/dotrun/hosts.rendered` (opt-in `--with-hosts`), `/etc/hosts` (`--apply-hosts`) | Rendered | `entries.common` substitutes `{host}` |
| `mise/` | `~/.config/mise` | Symlink (core) | Default tools: `fd`, `fzf`, `neovim`, `ripgrep`, `starship`, `zoxide` |
| `nvim/` | `~/.config/nvim` | Symlink (core) | Lazy.nvim config (`init.lua` + `lua/config/` + `lua/plugins/`) |
| `starship/` | `~/.config/starship.toml` | Symlink (core) | Prompt config with OS, Git, language, Docker, and Kubernetes status |
| `tuios/` | `~/.config/tuios/config.toml`, `~/.config/tuios/local.toml` | Symlink (core) | OS-specific theme overrides (`local.mac.toml`, `local.ubuntu.toml`) |
| `zsh/` | Reference template (not symlinked) | Reference | `install.sh` appends `helpers/init.zsh` hook to `~/.zshrc` |
| `iterm2/` | `com.googlecode.iterm2.plist` | Manual import | Optional iTerm2 profile preferences for macOS |

### Multi-Identity Git (`includeIf`)

To use separate Git identities or signing keys per directory, add an `[includeIf]` block to `~/.gitconfig.local`:

```ini
[includeIf "gitdir:~/personal/"]
  path = ~/.gitconfig.personal
```
