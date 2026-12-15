{ lib, ... }:
let
  sandboxPathsLine = "extra-sandbox-paths = /opt/certs/combined_certs.pem";
  line = lib.escapeShellArg sandboxPathsLine;
in
{
  home.activation.nixDaemonConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    confFile="/etc/nix/nix.conf"
    if [ -f "$confFile" ] && grep -qF ${line} "$confFile"; then
      $VERBOSE_ECHO "nix daemon config: sandbox-paths already present"
    elif [ -t 0 ] || sudo -n true 2>/dev/null; then
      echo "nix daemon config: adding extra-sandbox-paths (requires sudo)"
      printf '\n%s\n' ${line} | run sudo tee -a "$confFile" >/dev/null
      run sudo systemctl restart nix-daemon
    else
      echo "nix daemon config: skipping extra-sandbox-paths (sudo requires a password and no TTY is attached)."
      echo "Apply it manually with:"
      printf "  echo '%s' | sudo tee -a %s\n" ${line} "$confFile"
      echo "  sudo systemctl restart nix-daemon"
    fi
  '';
}
