# aliases/

Zsh aliases loaded by `helpers/init.zsh` (shared + OS-specific).

## `common.zsh`
- **Navigation & Shell**: `..`, `...`, `reload` (`source ~/.zshrc`), `comp-rebuild` (clears `~/.zcompdump*` and `exec zsh`)
- **Editor**: `v`, `vi`, `vim` → `nvim`
- **Git**: `gs`, `gd`, `gc`, `gp`, `gl`
- **Docker**: `dps`, `dcu`, `dcd`
- **Kubernetes**: `k`, `kgp`, `kgs`, `kga`, `kctx`, `kns`
- **TUIOS**: `t` (`tuios attach || tuios new main`), `ta` (`tuios attach`), `trl` (`tuios config apply`)
- **SSH Signing Keys**: `sign-unlock` (`ssh-add -t 12h`), `sign-lock` (`ssh-add -d`), `keys` (`ssh-add -l`) — honors `DOTRUN_SSH_SIGN_KEY` (default `id_ed25519_sign`)

## `mac.zsh`
- **Remote Ubuntu TUIOS**: `dssh` (`ssh desktop`), `dtui` (`ssh -t desktop "tuios attach || tuios"`)
- **BSD `ls` colors**: `ls`, `ll`, `la`

## `ubuntu.zsh`
- **GNU `ls` colors**: `ls`, `ll`, `la`
