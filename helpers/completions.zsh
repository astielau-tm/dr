# Zsh flag completions for dotrun scripts (loaded after compinit.zsh)
if (( $+functions[compdef] )); then
  _dotrun_setup() {
    _arguments \
      '--all[Run full setup]' \
      '--dr[Install dotrun CLI]' \
      '--register[Register collection with dr]' \
      '--ubuntu[Run Ubuntu bootstrap]' \
      '--mac[Run brew-free macOS bootstrap]' \
      '--configs[Link core configs]' \
      '--ssh[Generate missing SSH keys]' \
      '--with-ssh-os[Render OS/work SSH config]' \
      '--with-hosts[Render hosts entries]' \
      '--apply-hosts[Apply hosts entries to /etc/hosts]' \
      '*--mise-profile[Link a Mise profile]:profile:(all langs k8s ubuntu)' \
      '--overlay[Apply private overlay directory]:dir:_files -/' \
      '--conflict[Conflict policy]:mode:(ask dotrun existing)' \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without modifying HOME]' \
      '--touchid[Enable macOS Touch ID for sudo]' \
      '--secretive[Install/configure Secretive for macOS SSH auth/push]' \
      '--zsh-plugins[Install Zsh plugins into ~/.local/share/zsh]' \
      '--hooks[Enable local pre-commit hook]' \
      '--host[Host placeholder value]:host:' \
      '--user[Username placeholder value]:user:' \
      '--email[Email for SSH keys]:email:' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_install() {
    _arguments \
      '--host[Host placeholder value]:host:' \
      '--user[Username placeholder value]:user:' \
      '--with-ssh-os[Render OS/work SSH config]' \
      '--with-hosts[Render hosts entries]' \
      '--apply-hosts[Apply hosts entries to /etc/hosts]' \
      '*--mise-profile[Link a Mise profile]:profile:(all langs k8s ubuntu)' \
      '--overlay[Apply private overlay directory]:dir:_files -/' \
      '--conflict[Conflict policy]:mode:(ask dotrun existing)' \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without modifying HOME]' \
      '--no-zsh[Skip modifying ~/.zshrc]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_doctor() {
    _arguments \
      '--fix[Interactively resolve shadowed tools]' \
      '--nvim[Run headless Neovim checkhealth]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_clean() {
    _arguments \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without deleting]' \
      '(-y --yes)'{-y,--yes}'[Delete without prompting]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_uninstall() {
    _arguments \
      '--restore-backups[Restore *.bak* backups]' \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without modifying]' \
      '(-y --yes)'{-y,--yes}'[Proceed without prompting]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_hosts() {
    _arguments \
      '--host[Host placeholder value]:host:' \
      '--remove[Strip DOTRUN block from /etc/hosts]' \
      '(-n --dry-run)'{-n,--dry-run}'[Print without modifying]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_ssh_init() {
    _arguments \
      '--auth-sk[Use YubiKey FIDO2 for auth key]' \
      '--sign-sk[Use YubiKey FIDO2 for signing key]' \
      '--sk[Use YubiKey FIDO2 for both keys]' \
      '--verify-required[Require FIDO2 PIN/biometric]' \
      '--auth-key[Custom auth key filename]:name:' \
      '--sign-key[Custom signing key filename]:name:' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_ssh_rotate() {
    _arguments \
      '--auth[Rotate auth key only]' \
      '--sign[Rotate signing key only]' \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without modifying]' \
      '(-y --yes)'{-y,--yes}'[Skip confirmation]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_bench() {
    _arguments \
      '-n[Number of runs]:runs:' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_sync() {
    _arguments \
      '--no-install[Skip re-running install.sh --no-zsh]' \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without modifying anything]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_release() {
    _arguments \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without modifying files or git]' \
      '(-h --help)'{-h,--help}'[Show help]' \
      ':version:'
  }

  _dotrun_export() {
    _arguments \
      '-o[Output encrypted archive]:file:_files' \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without creating archive]' \
      '(-h --help)'{-h,--help}'[Show help]'
  }

  _dotrun_import() {
    _arguments \
      '(-n --dry-run)'{-n,--dry-run}'[Preview without extracting]' \
      '(-y --yes)'{-y,--yes}'[Extract without prompting]' \
      '(-h --help)'{-h,--help}'[Show help]' \
      ':archive:_files'
  }

  compdef _dotrun_setup setup.sh
  compdef _dotrun_install install.sh
  compdef _dotrun_doctor dot-doctor
  compdef _dotrun_sync dot-sync
  compdef _dotrun_clean dot-clean-backups
  compdef _dotrun_uninstall dot-uninstall
  compdef _dotrun_hosts hosts-sync
  compdef _dotrun_ssh_init ssh-init-keys
  compdef _dotrun_ssh_rotate ssh-rotate-keys
  compdef _dotrun_bench dot-bench
  compdef _dotrun_release dot-release
  compdef _dotrun_export dot-export
  compdef _dotrun_import dot-import
fi
