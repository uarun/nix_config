{
  pkgs,
  lib,
  inputs,
  ...
}:
{
  home.stateVersion = "25.11";

  home.packages =
    with pkgs;
    [
      #... System monitoring and utilities
      bandwhich
      bottom
      browsh
      ddgr
      dust
      duf
      glances
      gping
      gron
      gtop
      httpie
      kalker
      lnav
      miller
      most
      ncdu
      fastfetch
      procs
      tree-sitter

      #... Development tools
      dotnet-sdk_10 # ... .NET 10 SDK (includes runtime and ASP.NET Core runtime)
      android-tools # ... adb and fastboot for Android device debugging
      awscli2
      eksctl
      fd
      gh # ... GitHub CLI
      glab # ... GitLab CLI
      just
      k9s # ... Kubernetes cluster TUI
      kubectl
      kubectx # ... Fast kube context + namespace switching (provides kubectx & kubens)
      lazygit
      liquibase
      mermaid-cli
      pixi
      pandoc
      pnpm
      pre-commit
      procps
      ripgrep
      shellcheck
      tokei
      toxiproxy
      uv
      vscode
      yazi
      yq
      yubikey-manager # ... ykman CLI for YubiKey config (FIDO2/PIV/OATH)

      #... Coding-agent power tools (structural search/rewrite, lint/format, autonomous loops)
      ast-grep # ... AST-based code search & rewrite (sg) - syntax-aware refactors
      #... Pattern-based static analysis & security scanning
      #... Disabled: semgrep 1.180.0 imports mcp.server.fastmcp, removed in nixpkgs' mcp 2.x. Restore once nixpkgs fixes it.
      #... Relax the pyjwt pin: semgrep 1.172.0 wants ~=2.13.0, nixpkgs ships 2.14.0. Drop once nixpkgs fixes it.
      # (semgrep.overridePythonAttrs (old: {
      #   pythonRelaxDeps = old.pythonRelaxDeps ++ [ "pyjwt" ];
      # }))
      sd # ... Intuitive find/replace, safer than sed for agents
      ruff # ... Fast Python linter + formatter (pairs with uv)
      shfmt # ... Shell formatter (pairs with shellcheck)
      watchexec # ... Run commands on file change (edit->test loops)
      herdr # ... Terminal workspace manager for AI coding agents
      ripgrep-all # ... rg over PDFs, docx, zip, sqlite (rga)
      hyperfine # ... Statistical CLI benchmarking
      jless # ... Interactive JSON/YAML viewer
      mise # ... Polyglot runtime + task manager

      #... Agent self-verification guardrails (run before commit/push)
      typos # ... Source-code spell checker (identifiers/comments/docs)
      gitleaks # ... Secret scanning - block committed keys/tokens
      treefmt # ... Run every formatter in a repo via one command
      act # ... Run GitHub Actions locally before pushing
      trivy # ... Vulnerability + container + IaC scanning

      #... Per-ecosystem linters/formatters (matched to languages edited here)
      nixfmt # ... Nix formatter (RFC style)
      statix # ... Nix linter
      deadnix # ... Nix dead-code finder
      stylua # ... Lua formatter (neovim config)
      prettierd # ... Daemonized prettier (JS/TS) - fast in edit loops
      eslint_d # ... Daemonized eslint (JS/TS)
      golangci-lint # ... Aggregate Go linter

      #... Languages and build tools
      coursier # ... Scala
      gcc
      go
      cmake
      gnumake
      maven # ... Java build tool
      bun
      nodejs_24
      pyright
      typescript-language-server
      rustup
      (python3.withPackages (
        ps: with ps; [
          notebook # ... Jupyter Notebook (classic UI, v7)
          jupyterlab
          ipykernel
          ipywidgets
          jupytext # ... Pair .ipynb with .py for clean git diffs

          #... Starter data libraries
          numpy
          pandas
          polars
          pyarrow
          matplotlib
          seaborn
          plotly
          duckdb
        ]
      ))

      #... Node global tools (managed here instead of npm -g)
      agent-browser
      (pkgs.callPackage ../../packages/node/ctx7.nix { })
      (pkgs.callPackage ../../packages/node/excalidraw-edit.nix { })

      #... Language learning/tools
      exercism

      #... Cloud storage and backup
      rclone
      restic

      #... Text processing and data
      # tuir                 #... Text UI reddit
      duckdb # ... In-process SQL on CSV/JSON/Parquet files (static binary, no deps)
      sqlite.bin # ... SQLite3 CLI for lightweight relational databases
      visidata

      #... AI tools
      llama-cpp
      (lib.hiPrio parallel) # ... Higher priority than collision from llama-cpp

      #... Automation and infrastructure
      ansible
      sshpass

      #... Networking
      arp-scan
      nmap

      #... Documentation and cheatsheets
      cht-sh
      navi

      #... Graphics
      inkscape
      drawio # ... draw.io desktop; headless CLI export via `drawio --export` (Linux needs xvfb-run)

      #... Media & terminal recording
      exiftool # ... Read/write image, video and doc metadata (EXIF/IPTC/XMP)
      ffmpeg
      silicon
      vhs
      yt-dlp

      #... Archives and misc
      p7zip
      sc-im

      #... Container tools
      docker
      docker-compose
      lazydocker # ... Docker/Colima TUI (lazygit for containers)
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      bubblewrap # bwrap sandbox (Linux only)
      chromium # Headless browser for puppeteer/agent-browser (Linux; macOS uses Homebrew cask)
      xvfb-run # Virtual X display so `drawio --export` runs headless (macOS exports without it)
      corretto21 # Amazon Corretto OpenJDK 21 (Linux only)
      xsel # Clipboard management (Linux)
      xclip # Clipboard management (Linux)

      #... Fonts (macOS gets them from fonts.packages in modules/common.nix)
      inter
      nerd-fonts.iosevka
      nerd-fonts.iosevka-term
      (pkgs.callPackage ../../packages/fonts/iosevka-quill.nix { }) # ... "Iosevka Quill", built from a private build plan
    ]
    ++ lib.optionals (pkgs.stdenv.hostPlatform.isLinux && pkgs.stdenv.hostPlatform.isx86_64) [
      snowsql # Only available on x86_64-linux
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      jdk21 # OpenJDK 21 (macOS only, Linux uses Corretto)
      colima # ... Lightweight Docker VM for macOS (replaces Docker Desktop)
      stable-diffusion-cpp # ... sd-cli/sd-server for local FLUX.2 GGUF; Metal on Apple Silicon, CPU-only (useless) on Linux hosts

      #... Internet Computer (ICP) toolchain - prebuilt, darwin-only (not on work Linux hosts)
      (pkgs.callPackage ../../packages/icp/icp-cli.nix { })
      (pkgs.callPackage ../../packages/icp/ic-wasm.nix { })
      (pkgs.callPackage ../../packages/node/ic-mops.nix { }) # ... Motoko package manager (mops)
    ];

  home.sessionVariables = {
    MANPAGER = "most";
    PAGER = "less";
  };

  imports = [
    inputs.nix-index-database.homeModules.nix-index
    ./repo-path.nix
    ./aliases.nix
    ./programs/bat.nix
    ./programs/claude-code.nix
    ./programs/eza.nix
    ./programs/fzf.nix
    ./programs/git.nix
    ./programs/hyperframes.nix
    ./programs/kitty.nix
    ./programs/neovim.nix
    ./programs/nushell.nix
    ./programs/mcfly.nix
    ./programs/ssh.nix
    ./programs/tldr.nix
    ./programs/tmux.nix
    ./programs/wezterm.nix
    ./programs/zoxide.nix
    ./programs/zsh.nix
  ];

  programs = {
    home-manager = {
      enable = true;
    };

    broot.enable = true;
    btop.enable = true;
    htop.enable = true;
    jq.enable = true;
    less.enable = true;
    man.enable = true;
    nix-index.enable = true;
  };

  home.file.".inputrc".source = ./dotfiles/inputrc;
  home.file.".config/nix/nix.conf".text = "experimental-features = nix-command flakes\n";

  # Keep uv project venvs off the Nix python3: a venv pointing at /nix/store
  # breaks after a Python bump plus garbage collection.
  xdg.configFile."uv/uv.toml".text = ''
    python-preference = "only-managed"
  '';
  fonts.fontconfig.enable = pkgs.stdenv.hostPlatform.isLinux;
}
