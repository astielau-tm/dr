# Maintain a single persistent ssh-agent socket across TUIOS panes and SSH reconnects
export SSH_AUTH_SOCK="$HOME/.ssh/agent.sock"

ssh-add -l >/dev/null 2>&1
if [[ $? -eq 2 ]]; then
  rm -f "$SSH_AUTH_SOCK"
  eval "$(ssh-agent -t 12h -a "$SSH_AUTH_SOCK")" >/dev/null
fi

# Opt-in: prompt for the signing key once per reboot (set DOTRUN_SSH_AUTO_UNLOCK=1 in ~/.drrc)
_SIGN_KEY_PATH="$HOME/.ssh/${DOTRUN_SSH_SIGN_KEY:-id_ed25519_sign}"
if [[ "${DOTRUN_SSH_AUTO_UNLOCK:-0}" == "1" && -o interactive && -f "${_SIGN_KEY_PATH}.pub" ]]; then
  SIGN_FP=$(ssh-keygen -lf "${_SIGN_KEY_PATH}.pub" | awk '{print $2}')
  if ! ssh-add -l 2>/dev/null | grep -q "$SIGN_FP"; then
    ssh-add -t 12h "$_SIGN_KEY_PATH"
  fi
fi
unset _SIGN_KEY_PATH