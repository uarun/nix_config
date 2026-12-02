{
  pkgs,
  config,
  ...
}:
let
  # Local clone of this repo; same per-host layout as neovimRepoPath in neovim.nix.
  repoPath =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/nix_config"
    else
      "${config.home.homeDirectory}/repos/nix_config";
in
{
  # Claude Code status line. Linked out of the store so edits in this repo take
  # effect on the next refresh, without a rebuild. Claude Code rewrites
  # ~/.claude/settings.json itself, so that file stays unmanaged; it needs:
  #   "statusLine": {"type": "command",
  #                  "command": "~/.claude/scripts/cc-statusline-v2.sh",
  #                  "refreshInterval": 30}
  # Scenario tests: programs/claude-code/statusline-tests/run.sh
  home.file.".claude/scripts/cc-statusline-v2.sh".source =
    config.lib.file.mkOutOfStoreSymlink "${repoPath}/modules/home-manager/programs/claude-code/statusline.sh";
}
