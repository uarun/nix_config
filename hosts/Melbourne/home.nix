{ lib, ... }:
{
  #... Point ssh at the homelab guarded user agent, which hl-unlock starts and
  #... hl-lock stops. mkAfter places it after the shared zsh setup, so no earlier
  #... line can replace it. GitHub keys use their own agent (see programs/ssh.nix).
  programs.zsh.initContent = lib.mkAfter ''
    export SSH_AUTH_SOCK="$HOME/.local/state/homelab/user.sock"
  '';

  #... The guarded agent refuses adds, so ssh should not try.
  programs.ssh.settings."*".AddKeysToAgent = "no";
}
