#!/usr/bin/env bats

setup() {
  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
}

@test "all scripts pass bash -n and --help with dr usage" {
  bash -n "$REPO_ROOT/bootstrap.sh"
  run "$REPO_ROOT/bootstrap.sh" --help
  [ "$status" -eq 0 ]

  for f in "$REPO_ROOT"/scripts/*; do
    [[ "$f" == *.md ]] && continue
    bash -n "$f"
    run "$f" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"dr "* ]]
  done
}

@test "all zsh helpers and aliases pass zsh -n" {
  if ! command -v zsh >/dev/null 2>&1; then
    skip "zsh not installed"
  fi
  for f in "$REPO_ROOT"/helpers/*.zsh "$REPO_ROOT"/aliases/*.zsh; do
    zsh -n "$f"
  done
}

@test "install.sh links core configs, hardens ~/.ssh, and is idempotent" {
  run "$REPO_ROOT/scripts/install.sh"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.gitconfig" ]
  [ -L "$HOME/.gitignore_global" ]
  [ -L "$HOME/.config/mise/config.toml" ]
  [ -L "$HOME/.config/mise/profiles" ]
  [ -L "$HOME/.config/nvim/init.lua" ]
  [ -L "$HOME/.config/starship.toml" ]
  [ -L "$HOME/.ssh/config" ]
  [ -f "$HOME/.gitconfig.local" ]
  local ssh_mode
  ssh_mode="$(stat -c '%a' "$HOME/.ssh" 2>/dev/null || stat -f '%Lp' "$HOME/.ssh")"
  [ "$ssh_mode" = "700" ]
  [ "$(grep -c 'helpers/init.zsh' "$HOME/.zshrc")" -eq 1 ]

  # Re-run must not duplicate ~/.zshrc hook or fail
  run "$REPO_ROOT/scripts/install.sh"
  [ "$status" -eq 0 ]
  [ "$(grep -c 'helpers/init.zsh' "$HOME/.zshrc")" -eq 1 ]
}

@test "install.sh --dry-run previews without modifying HOME" {
  run bash -c '"$1/scripts/install.sh" --dry-run --with-hosts --host drybox.local </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Dry-run:"* ]]
  [ ! -e "$HOME/.gitconfig" ]
  [ ! -e "$HOME/.zshrc" ]
  [ ! -e "$HOME/.config/dotrun/hosts.rendered" ]
}

@test "install.sh --conflict existing preserves pre-existing files" {
  echo "keep-my-starship" > "$HOME/.config/starship.toml" 2>/dev/null || {
    mkdir -p "$HOME/.config"
    echo "keep-my-starship" > "$HOME/.config/starship.toml"
  }
  run bash -c '"$1/scripts/install.sh" --no-zsh --conflict existing </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ ! -L "$HOME/.config/starship.toml" ]
  [ "$(cat "$HOME/.config/starship.toml")" = "keep-my-starship" ]
}

@test "dotrun.collection.yml name matches bootstrap.sh COLLECTION_NAME and has valid semver" {
  local yml_name yml_ver
  yml_name="$(awk -F': *' '/^name:/{print $2; exit}' "$REPO_ROOT/dotrun.collection.yml")"
  yml_ver="$(awk -F': *' '/^version:/{print $2; exit}' "$REPO_ROOT/dotrun.collection.yml")"
  grep -Fq "DOTRUN_COLLECTION_NAME:-${yml_name}" "$REPO_ROOT/bootstrap.sh"
  [[ "$yml_ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
}

@test "install.sh interactive conflict prompt keeps existing file on 'k'" {
  if ! command -v script >/dev/null 2>&1; then
    skip "script (util-linux) not installed"
  fi
  mkdir -p "$HOME/.config"
  echo "keep-interactive" > "$HOME/.config/starship.toml"
  run bash -c 'printf "k\n" | script -qec "$1/scripts/install.sh --no-zsh" /dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ ! -L "$HOME/.config/starship.toml" ]
  [ "$(cat "$HOME/.config/starship.toml")" = "keep-interactive" ]
}

@test "install.sh --no-zsh skips modifying ~/.zshrc" {
  run "$REPO_ROOT/scripts/install.sh" --no-zsh
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/.zshrc" ]
}

@test "install.sh backup_if_needed does not clobber existing .bak and prints diff" {
  echo "old-config" > "$HOME/.gitconfig"
  echo "previous-bak" > "$HOME/.gitconfig.bak"

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.gitconfig.bak")" = "previous-bak" ]
  ls "$HOME/.gitconfig.bak."* >/dev/null 2>&1
  [[ "$output" == *"Diff ("* ]]
}

@test "install.sh migrates existing ~/.ssh/config into ~/.ssh/config.local (600)" {
  mkdir -p "$HOME/.ssh"
  cat > "$HOME/.ssh/config" <<'EOF'
Host custom-gh
  HostName github.com
  User git
EOF

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.ssh/config.local" ]
  local mode
  mode="$(stat -c '%a' "$HOME/.ssh/config.local" 2>/dev/null || stat -f '%Lp' "$HOME/.ssh/config.local")"
  [ "$mode" = "600" ]
  grep -Fq "Host custom-gh" "$HOME/.ssh/config.local"
}

@test "install.sh semantically merges new SSH directives into an existing Host block in config.local" {
  mkdir -p "$HOME/.ssh"
  cat > "$HOME/.ssh/config.local" <<'EOF'
Host mybox
  HostName mybox.internal
  User alice
EOF
  cat > "$HOME/.ssh/config" <<'EOF'
Host mybox
  HostName mybox.internal
  Port 2222
  LocalForward 8080 localhost:8080
EOF

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ "$(grep -c '^Host mybox$' "$HOME/.ssh/config.local")" -eq 1 ]
  grep -Fq "User alice" "$HOME/.ssh/config.local"
  grep -Fq "Port 2222" "$HOME/.ssh/config.local"
  grep -Fq "LocalForward 8080 localhost:8080" "$HOME/.ssh/config.local"
}

@test "install.sh migrates [user], [url], and conflicting git keys into ~/.gitconfig.local" {
  cat > "$HOME/.gitconfig" <<'EOF'
[user]
  name = Alice
  email = alice@example.com
  signingkey = ~/.ssh/id_ed25519_sign.pub
[core]
  editor = vim
[url "git@custom:org/"]
  insteadOf = https://github.com/org/
EOF

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.gitconfig.local" ]
  [ "$(git config -f "$HOME/.gitconfig.local" --get user.name)" = "Alice" ]
  [ "$(git config -f "$HOME/.gitconfig.local" --get user.email)" = "alice@example.com" ]
  [ "$(git config -f "$HOME/.gitconfig.local" --get core.editor)" = "vim" ]
  [ "$(git config -f "$HOME/.gitconfig.local" --get url.git@custom:org/.insteadof)" = "https://github.com/org/" ]
}

@test "install.sh safely upgrades legacy directory symlinks (~/.config/mise, ~/.config/nvim) without self-linking" {
  mkdir -p "$HOME/.config"
  ln -sfn "$REPO_ROOT/configs/mise" "$HOME/.config/mise"
  ln -sfn "$REPO_ROOT/configs/nvim" "$HOME/.config/nvim"

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ ! -L "$HOME/.config/mise" ]
  [ ! -L "$HOME/.config/nvim" ]
  [ -f "$REPO_ROOT/configs/mise/config.toml" ]
  [ ! -L "$REPO_ROOT/configs/mise/config.toml" ]
  [ -f "$REPO_ROOT/configs/nvim/init.lua" ]
  [ ! -L "$REPO_ROOT/configs/nvim/init.lua" ]
}

@test "install.sh preserves custom nvim plugin files and resolves init.lua per-file" {
  mkdir -p "$HOME/.config/nvim/lua/plugins"
  echo "-- my custom plugin" > "$HOME/.config/nvim/lua/plugins/custom.lua"
  echo "-- old init" > "$HOME/.config/nvim/init.lua"

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.config/nvim/lua/plugins/custom.lua" ]
  [ "$(cat "$HOME/.config/nvim/lua/plugins/custom.lua")" = "-- my custom plugin" ]
  [ -L "$HOME/.config/nvim/init.lua" ]
  [ -f "$HOME/.config/nvim/init.lua.bak" ]
}

@test "install.sh semantically merges TUIOS config.toml into local.override.toml" {
  mkdir -p "$HOME/.config/tuios"
  cat > "$HOME/.config/tuios/config.toml" <<'EOF'
[appearance]
theme = "dracula"
custom_flag = true
EOF

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.config/tuios/local.override.toml" ]
  grep -Fq 'theme = "dracula"' "$HOME/.config/tuios/local.override.toml"
  grep -Fq 'custom_flag = true' "$HOME/.config/tuios/local.override.toml"
}

@test "install.sh interactive Mise conflict chooses dotrun on 'd'" {
  if ! command -v script >/dev/null 2>&1; then
    skip "script (util-linux) not installed"
  fi
  mkdir -p "$HOME/.config/mise"
  cat > "$HOME/.config/mise/config.toml" <<'EOF'
[tools]
fzf = "0.50.0"
EOF

  run bash -c 'printf "U\nd\n" | script -qec "$1/scripts/install.sh --no-zsh" /dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  ! grep -Fq 'fzf = "0.50.0"' "$HOME/.config/mise/config.local.toml" 2>/dev/null
}

@test "install.sh merges extra and conflicting mise tools into config.local.toml" {
  mkdir -p "$HOME/.config/mise"
  cat > "$HOME/.config/mise/config.toml" <<'EOF'
[tools]
fzf = "0.50.0"
ffmpeg = "latest"
EOF

  run bash -c '"$1/scripts/install.sh" --no-zsh </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.config/mise/config.local.toml" ]
  grep -Fq 'fzf = "0.50.0"' "$HOME/.config/mise/config.local.toml"
  grep -Fq 'ffmpeg = "latest"' "$HOME/.config/mise/config.local.toml"
}

@test "install.sh substitutes {host} safely (including &) without dirtying template" {
  run "$REPO_ROOT/scripts/install.sh" --no-zsh --with-hosts --host 'my&box.local'
  [ "$status" -eq 0 ]
  grep -Fqx "127.0.1.1 my&box.local" "$HOME/.config/dotrun/hosts.rendered"
  grep -Fq "{host}" "$REPO_ROOT/configs/hosts/entries.ubuntu"
}

@test "install.sh --with-hosts fails cleanly without --host in non-interactive mode" {
  run bash -c '"$1/scripts/install.sh" --no-zsh --with-hosts </dev/null' _ "$REPO_ROOT"
  [ "$status" -ne 0 ]
  [[ "$output" == *"{host}"* ]]
}

@test "hosts-sync --dry-run renders {host} and fails without --host non-interactively" {
  run "$REPO_ROOT/scripts/hosts-sync" --dry-run --host "devbox.local"
  [ "$status" -eq 0 ]
  [[ "$output" == *"127.0.1.1 devbox.local"* ]]
  [[ "$output" != *"{host}"* ]]

  run bash -c '"$1/scripts/hosts-sync" --dry-run </dev/null' _ "$REPO_ROOT"
  [ "$status" -ne 0 ]
}

@test "dot-clean-backups respects --dry-run, refuses non-interactive without --yes, and scopes to dotrun targets" {
  touch "$HOME/.gitconfig.bak" "$HOME/.gitconfig.bak.20260101" "$HOME/unrelated.bak"

  run "$REPO_ROOT/scripts/dot-clean-backups" --dry-run
  [ "$status" -eq 0 ]
  [ -f "$HOME/.gitconfig.bak" ]
  [ -f "$HOME/.gitconfig.bak.20260101" ]

  run bash -c '"$1/scripts/dot-clean-backups" </dev/null' _ "$REPO_ROOT"
  [ "$status" -ne 0 ]

  run "$REPO_ROOT/scripts/dot-clean-backups" --yes
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/.gitconfig.bak" ]
  [ ! -e "$HOME/.gitconfig.bak.20260101" ]
  [ -f "$HOME/unrelated.bak" ]
}

@test "ssh-init-keys rejects invalid key names and non-TTY passphrase prompts" {
  run "$REPO_ROOT/scripts/ssh-init-keys" --auth-key "../evil" "test@example.com"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Invalid key filename"* ]]

  run bash -c '"$1/scripts/ssh-init-keys" "test@example.com" </dev/null' _ "$REPO_ROOT"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Interactive TTY required"* ]]
}

@test "macos-touchid-sudo skips cleanly on non-macOS" {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    skip "running on macOS"
  fi
  run "$REPO_ROOT/scripts/macos-touchid-sudo"
  [ "$status" -eq 0 ]
  [[ "$output" == *"macOS-only"* ]]
}

@test "setup.sh --configs --with-hosts works end-to-end" {
  run "$REPO_ROOT/scripts/setup.sh" --configs --with-hosts --host "setupbox.local"
  [ "$status" -eq 0 ]
  grep -Fqx "127.0.1.1 setupbox.local" "$HOME/.config/dotrun/hosts.rendered"
}

@test "hosts-sync --dry-run includes ~/.config/dotrun/hosts.local when present" {
  mkdir -p "$HOME/.config/dotrun"
  echo "10.0.0.42 internal.local" > "$HOME/.config/dotrun/hosts.local"
  run "$REPO_ROOT/scripts/hosts-sync" --dry-run --host "devbox.local"
  [ "$status" -eq 0 ]
  [[ "$output" == *"10.0.0.42 internal.local"* ]]
}

@test "hosts-sync --remove --dry-run strips DOTRUN block" {
  run "$REPO_ROOT/scripts/hosts-sync" --remove --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" != *"# BEGIN DOTRUN"* ]]
}

@test "dot-uninstall unlinks dotrun symlinks, cleans ~/.zshrc, and restores backups" {
  echo "original-gitconfig" > "$HOME/.gitconfig"
  run bash -c '"$1/scripts/install.sh" </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.gitconfig" ]
  grep -Fq "helpers/init.zsh" "$HOME/.zshrc"

  run "$REPO_ROOT/scripts/dot-uninstall" --dry-run
  [ "$status" -eq 0 ]
  [ -L "$HOME/.gitconfig" ]

  run "$REPO_ROOT/scripts/dot-uninstall" --restore-backups --yes
  [ "$status" -eq 0 ]
  [ ! -L "$HOME/.gitconfig" ]
  [ "$(cat "$HOME/.gitconfig")" = "original-gitconfig" ]
  ! grep -Fq "helpers/init.zsh" "$HOME/.zshrc"
}

@test "dot-doctor runs cleanly in isolated HOME without agent or keys" {
  run env SSH_AUTH_SOCK="" "$REPO_ROOT/scripts/dot-doctor"
  [ "$status" -eq 0 ]
  [[ "$output" == *"=== SSH Agent ==="* ]]
  [[ "$output" == *"=== SSH Permissions Check ==="* ]]
  [[ "$output" == *"=== Signing Key Check ==="* ]]
  [[ "$output" == *"=== Push Key Isolation Check ==="* ]]
  [[ "$output" == *"=== Mise vs System Tool Shadowing Check ==="* ]]
  [[ "$output" == *"=== SSH Key Age Check (>365 days) ==="* ]]
  [[ "$output" == *"=== Screen Lock / Idle Timeout Check ==="* ]]
  [[ "$output" == *"=== Neovim Prerequisites Check ==="* ]]
}

@test "install.sh --mise-profile links langs and k8s profiles (and supports 'all')" {
  run bash -c '"$1/scripts/install.sh" --no-zsh --mise-profile all </dev/null' _ "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.config/mise/config.langs.toml" ]
  [ -L "$HOME/.config/mise/config.k8s.toml" ]
  [ -L "$HOME/.config/mise/config.ubuntu.toml" ] || [ -L "$HOME/.config/mise/config.mac.toml" ] || true
}

@test "ssh-rotate-keys --dry-run lists existing keys without modifying them" {
  mkdir -p "$HOME/.ssh"
  echo "dummy-auth" > "$HOME/.ssh/id_ed25519"
  run "$REPO_ROOT/scripts/ssh-rotate-keys" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Dry-run: would archive"* ]]
  [ -f "$HOME/.ssh/id_ed25519" ]
}

@test "install.sh --overlay renders private hosts.local and ssh config.local" {
  local overlay="$BATS_TEST_TMPDIR/overlay"
  mkdir -p "$overlay/configs/hosts" "$overlay/configs/ssh"
  echo "127.0.1.1 {host}" > "$overlay/configs/hosts/entries.ubuntu"
  echo "10.1.2.3 internal.service" >> "$overlay/configs/hosts/entries.ubuntu"
  cat > "$overlay/configs/ssh/config.ubuntu" <<'EOF'
Host corp
  HostName {host}
  User {username}
EOF

  run bash -c '"$1/scripts/install.sh" --no-zsh --overlay "$2" --host work.local --user alice </dev/null' _ "$REPO_ROOT" "$overlay"
  [ "$status" -eq 0 ]
  grep -Fqx "10.1.2.3 internal.service" "$HOME/.config/dotrun/hosts.local"
  grep -Fq "HostName work.local" "$HOME/.ssh/config.local"
  grep -Fq "User alice" "$HOME/.ssh/config.local"
}

@test "bootstrap-mac.sh skips cleanly on non-macOS" {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    skip "running on macOS"
  fi
  run "$REPO_ROOT/scripts/bootstrap-mac.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"macOS-only"* ]]
}

@test "dot-sync --dry-run previews update steps without modifying anything" {
  run "$REPO_ROOT/scripts/dot-sync" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Dry-run:"* ]]
}

@test "dot-export and dot-import support --dry-run and fail safely on missing inputs" {
  echo "[user]" > "$HOME/.gitconfig.local"
  run "$REPO_ROOT/scripts/dot-export" --dry-run -o "$BATS_TEST_TMPDIR/out.enc"
  [ "$status" -eq 0 ]
  [[ "$output" == *".gitconfig.local"* ]]
  [[ "$output" == *"Dry-run:"* ]]

  run "$REPO_ROOT/scripts/dot-import" "$BATS_TEST_TMPDIR/missing.enc"
  [ "$status" -ne 0 ]

  touch "$BATS_TEST_TMPDIR/fake.enc"
  run "$REPO_ROOT/scripts/dot-import" "$BATS_TEST_TMPDIR/fake.enc" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Dry-run:"* ]]

  # Refuse plaintext export if neither age nor gpg is on PATH
  local no_enc_bin="$BATS_TEST_TMPDIR/no-enc-bin"
  mkdir -p "$no_enc_bin"
  for cmd in bash date tar chmod; do
    ln -s "$(command -v "$cmd")" "$no_enc_bin/$cmd"
  done
  run env PATH="$no_enc_bin" "$REPO_ROOT/scripts/dot-export" -o "$BATS_TEST_TMPDIR/no-enc.enc"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Neither 'age' nor 'gpg'"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/no-enc.enc" ]
}

@test "dot-release validates semver and supports --dry-run" {
  run "$REPO_ROOT/scripts/dot-release" "not-a-version"
  [ "$status" -ne 0 ]

  run "$REPO_ROOT/scripts/dot-release" "9.9.9" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Dry-run: would set version: 9.9.9"* ]]
}

@test "dot-bench -n 1 runs interactive zsh startup benchmark" {
  if ! command -v zsh >/dev/null 2>&1; then
    skip "zsh not installed"
  fi
  run "$REPO_ROOT/scripts/dot-bench" -n 1
  [ "$status" -eq 0 ]
  [[ "$output" == *"Summary: min="* ]]
}

@test "dot-doctor warns on broken symlinks and missing KUBECONFIG entries" {
  mkdir -p "$HOME/.config"
  ln -sfn "/nonexistent/dotrun/target" "$HOME/.config/broken.link"
  run env SSH_AUTH_SOCK="" KUBECONFIG="/nonexistent/kube.config" "$REPO_ROOT/scripts/dot-doctor"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN: Broken symlink:"* ]]
  [[ "$output" == *"WARN: KUBECONFIG entry missing:"* ]]
}

@test "dot-doctor warns on unresolved {host} placeholder in rendered config" {
  mkdir -p "$HOME/.ssh"
  echo "HostName {host}" > "$HOME/.ssh/config.os"
  run env SSH_AUTH_SOCK="" "$REPO_ROOT/scripts/dot-doctor"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN: Unresolved {host}/{username} placeholder"* ]]
}

@test "dot-doctor warns on insecure ~/.ssh permissions" {
  mkdir -p "$HOME/.ssh"
  chmod 755 "$HOME/.ssh"
  run env SSH_AUTH_SOCK="" "$REPO_ROOT/scripts/dot-doctor"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN: ~/.ssh permissions are 755"* ]]
}

@test "dot-doctor warns when a mise tool shadows a pre-installed binary" {
  mkdir -p "$HOME/.config/mise" "$HOME/.local/bin" "$HOME/.local/share/mise/installs/ripgrep/14.0/bin"
  cat > "$HOME/.config/mise/config.toml" <<'EOF'
[tools]
ripgrep = "latest"
EOF
  printf '#!/bin/sh\nexit 0\n' > "$HOME/.local/bin/rg"
  printf '#!/bin/sh\nexit 0\n' > "$HOME/.local/share/mise/installs/ripgrep/14.0/bin/rg"
  chmod +x "$HOME/.local/bin/rg" "$HOME/.local/share/mise/installs/ripgrep/14.0/bin/rg"

  run env SSH_AUTH_SOCK="" "$REPO_ROOT/scripts/dot-doctor"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN: 'rg' exists in both mise"* ]]
  [[ "$output" == *"mise uninstall ripgrep"* ]]
  [[ "$output" == *"DESTRUCTIVE"* ]]
}

make_darwin_uname_shim() {
  local shim_dir="$BATS_TEST_TMPDIR/darwin-bin"
  mkdir -p "$shim_dir"
  cat > "$shim_dir/uname" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "-s" ]]; then
  echo "Darwin"
else
  /usr/bin/uname "$@"
fi
EOF
  chmod +x "$shim_dir/uname"
  echo "$shim_dir"
}

@test "macOS: install.sh --with-ssh-os renders config.mac, links .gitconfig.mac and local.mac.toml" {
  local shim_dir ssh_os_mode
  shim_dir="$(make_darwin_uname_shim)"

  run env PATH="$shim_dir:$PATH" "$REPO_ROOT/scripts/install.sh" \
    --no-zsh --with-ssh-os --host 'mac&box.local' --user 'alice&bob'
  [ "$status" -eq 0 ]
  [ -f "$HOME/.ssh/config.os" ]
  [ ! -L "$HOME/.ssh/config.os" ]
  ssh_os_mode="$(stat -c '%a' "$HOME/.ssh/config.os" 2>/dev/null || stat -f '%Lp' "$HOME/.ssh/config.os")"
  [ "$ssh_os_mode" = "600" ]
  grep -Fq "HostName mac&box.local" "$HOME/.ssh/config.os"
  grep -Fq "User alice&bob" "$HOME/.ssh/config.os"
  ! grep -qE '\{host\}|\{username\}' "$HOME/.ssh/config.os"
  grep -Fq "{host}" "$REPO_ROOT/configs/ssh/config.mac"
  [ "$(readlink "$HOME/.gitconfig.os")" = "$REPO_ROOT/configs/git/.gitconfig.mac" ]
  [ "$(readlink "$HOME/.config/tuios/local.toml")" = "$REPO_ROOT/configs/tuios/local.mac.toml" ]
}

@test "macos-secretive skips cleanly on non-macOS" {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    skip "running on macOS"
  fi
  run "$REPO_ROOT/scripts/macos-secretive"
  [ "$status" -eq 0 ]
  [[ "$output" == *"macOS-only"* ]]
}

@test "macOS: macos-secretive --dry-run prints IdentityAgent config" {
  local shim_dir
  shim_dir="$(make_darwin_uname_shim)"

  run env PATH="$shim_dir:$PATH" "$REPO_ROOT/scripts/macos-secretive" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"IdentityAgent"* ]]
  [[ "$output" == *"config.secretive"* ]]
}

@test "macOS: macos-touchid-sudo --dry-run outputs pam_tid.so config" {
  local shim_dir
  shim_dir="$(make_darwin_uname_shim)"

  run env PATH="$shim_dir:$PATH" "$REPO_ROOT/scripts/macos-touchid-sudo" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"pam_tid.so"* ]]
}

@test "bootstrap.sh registers collection via dr -col add and runs setup.sh" {
  local col_dir="$HOME/.local/share/dotrun/collections/astielau-tm"
  local shim_dir="$BATS_TEST_TMPDIR/dr-bin"
  mkdir -p "$shim_dir"

  cat > "$shim_dir/dr" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "-col" && "\${2:-}" == "list" ]]; then
  exit 0
elif [[ "\${1:-}" == "-col" && "\${2:-}" == "add" ]]; then
  mkdir -p "$col_dir"
  cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/helpers" "$REPO_ROOT/aliases" "$REPO_ROOT/configs" "$col_dir/"
  cp "$REPO_ROOT/dotrun.collection.yml" "$col_dir/"
  exit 0
fi
exit 0
EOF
  chmod +x "$shim_dir/dr"

  run env PATH="$shim_dir:$PATH" "$REPO_ROOT/bootstrap.sh" --configs --with-hosts --host "bootbox.local"
  [ "$status" -eq 0 ]
  [ -d "$col_dir/scripts" ]
  grep -Fqx "127.0.1.1 bootbox.local" "$HOME/.config/dotrun/hosts.rendered"
}

@test "macOS: hosts-sync --dry-run works on Darwin" {
  local shim_dir
  shim_dir="$(make_darwin_uname_shim)"

  run env PATH="$shim_dir:$PATH" "$REPO_ROOT/scripts/hosts-sync" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"# BEGIN DOTRUN"* ]]
  [[ "$output" == *"# END DOTRUN"* ]]
}
