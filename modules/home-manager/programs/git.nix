{ pkgs, ... }:
let
  stripClaudeCoauthor = pkgs.writeShellApplication {
    name = "strip-claude-coauthor";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gawk
    ];
    text = builtins.readFile ./git-hooks/strip-claude-coauthor.sh;
  };
in
{
  programs = {
    git = {
      enable = true;

      settings = {
        alias = {
          co = "checkout";
          dc = "diff --cached";
          dt = "difftool";
          unstash = "stash pop";
        };

        github.user = "uarun";
        commit.verbose = true;
        pull.rebase = true;

        # ... Config-based hook: runs in every repo, next to each repo's own .git/hooks
        hook.strip-claude-coauthor = {
          event = "commit-msg";
          command = "${stripClaudeCoauthor}/bin/strip-claude-coauthor";
        };
      };
    };

    difftastic = {
      enable = true;
      git = {
        enable = true;
        # ... `both` writes diff.external and the difftool config, so the `dt` alias works
        mode = "both";
      };
    };
  };
}
