_: {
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
