{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Local clone location of this repo for live-edit symlinks and host aliases.
  # Differs per platform by default: macOS clones to ~/nix_config, Linux to
  # ~/repos/nix_config. Hosts can override nixConfig.repoPath if the clone lives elsewhere.
  defaultRepoPath =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/nix_config"
    else
      "${config.home.homeDirectory}/repos/nix_config";
in
{
  options.nixConfig.repoPath = lib.mkOption {
    type = lib.types.str;
    default = defaultRepoPath;
    description = "Local clone path of this nix_config repository.";
  };

  config = {
    #... mkOutOfStoreSymlink points outside the store by design, so Nix cannot
    #... verify the targets. Check every live-edit target before writeBoundary:
    #... otherwise a clone in an unexpected location activates cleanly and leaves
    #... dangling symlinks (Neovim loses its Lua config, the statusline vanishes).
    home.activation.checkRepoPath = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
      repoPath=${lib.escapeShellArg config.nixConfig.repoPath}
      if [ ! -d "$repoPath" ]; then
        echo "ERROR: nix_config clone not found at $repoPath" >&2
        echo "Clone this repo to $repoPath on this host, or override nixConfig.repoPath." >&2
        exit 1
      fi
      for target in \
        "$repoPath/modules/home-manager/programs/nvim/lua" \
        "$repoPath/modules/home-manager/programs/claude-code/statusline.sh"; do
        if [ ! -e "$target" ]; then
          echo "ERROR: out-of-store symlink target not found: $target" >&2
          echo "Clone the full repo to $repoPath, or override nixConfig.repoPath." >&2
          exit 1
        fi
      done
    '';
  };
}
