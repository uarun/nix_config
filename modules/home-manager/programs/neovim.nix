{
  pkgs,
  lib,
  config,
  ...
}:
let
  # Treesitter grammars — all languages, compiled by Nix
  treesitter = pkgs.vimPlugins.nvim-treesitter.withAllGrammars;
  treesitterGrammars = pkgs.symlinkJoin {
    name = "nvim-treesitter-grammars";
    paths = treesitter.dependencies;
  };

  # All plugins provided to lazy.nvim via dev.path linkFarm.
  # These must cover all dependencies of the lang extras imported in initLua below.
  # If a plugin is missing here, dev.fallback = true will clone it from GitHub at runtime.
  plugins = with pkgs.vimPlugins; [
    # Core
    LazyVim
    lazy-nvim
    snacks-nvim

    # Completion
    {
      name = "blink.cmp";
      path = blink-cmp;
    }
    friendly-snippets

    # UI
    bufferline-nvim
    lualine-nvim
    noice-nvim
    nui-nvim
    mini-icons

    # Colorschemes
    {
      name = "catppuccin";
      path = catppuccin-nvim;
    }
    tokyonight-nvim # required by LazyVim default; disabled in colorscheme.lua

    # Editor
    flash-nvim
    fzf-lua
    gitsigns-nvim
    grug-far-nvim
    neo-tree-nvim
    todo-comments-nvim
    trouble-nvim
    which-key-nvim

    # Coding
    conform-nvim
    nvim-lint
    nvim-lspconfig
    lazydev-nvim
    mini-ai
    mini-pairs
    ts-comments-nvim
    nvim-ts-autotag

    # Treesitter
    nvim-treesitter
    nvim-treesitter-textobjects

    # Lang extra dependencies
    crates-nvim
    markdown-preview-nvim
    nvim-jdtls
    nvim-metals
    render-markdown-nvim
    rustaceanvim
    SchemaStore-nvim
    venv-selector-nvim

    # UI effects
    smear-cursor-nvim

    # Util
    persistence-nvim
    plenary-nvim
  ];

  # Convert plugin derivations to { name, path } for linkFarm
  mkEntryFromDrv =
    drv:
    if lib.isDerivation drv then
      {
        name = "${lib.getName drv}";
        path = drv;
      }
    else
      drv;

  lazyPath = pkgs.linkFarm "lazy-plugins" (builtins.map mkEntryFromDrv plugins);
in
{
  programs.neovim = {
    enable = true;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;
    defaultEditor = true;

    withNodeJs = true;
    withRuby = true;
    withPython3 = true;

    # Only lazy.nvim is loaded as a Nix plugin — it bootstraps everything else
    plugins = with pkgs.vimPlugins; [ lazy-nvim ];

    extraPackages = with pkgs; [
      # Core tools (neovim runtime deps)
      ripgrep
      fd
      fzf
      lazygit
      git
      tree-sitter

      # Lua
      lua-language-server
      stylua

      # Nix
      nil
      nixfmt
      statix

      # Go
      gopls
      gofumpt
      gotools # goimports
      golangci-lint # linter (nvim-lint)
      delve

      # TypeScript / JavaScript
      vtsls
      prettierd

      # Python
      pyright
      ruff

      # Java
      jdt-language-server

      # YAML
      yaml-language-server

      # JSON / HTML / CSS / ESLint
      vscode-langservers-extracted

      # Markdown
      marksman # LSP
      markdownlint-cli2 # linter (nvim-lint)

      # TOML
      taplo # LSP

      # Docker
      dockerfile-language-server
      docker-compose-language-service
      hadolint # Dockerfile linter (nvim-lint)

      # Bash / Shell
      bash-language-server
      shellcheck
      shfmt

      # Scala
      metals
    ];

    initLua =
      # lua
      ''
        -- Bootstrap lazy.nvim with Nix-provided plugins
        require("lazy").setup({
          defaults = { lazy = true },
          dev = {
            path = "${lazyPath}",
            patterns = { "" },
            -- ... Plugins come from the Nix plugin list; never clone from GitHub at runtime
            fallback = false,
          },
          spec = {
            { "LazyVim/LazyVim", import = "lazyvim.plugins" },

            -- Language extras (declared here instead of lazyvim.json)
            { import = "lazyvim.plugins.extras.lang.nix" },
            { import = "lazyvim.plugins.extras.lang.go" },
            { import = "lazyvim.plugins.extras.lang.rust" },
            { import = "lazyvim.plugins.extras.lang.typescript" },
            { import = "lazyvim.plugins.extras.lang.python" },
            { import = "lazyvim.plugins.extras.lang.java" },
            { import = "lazyvim.plugins.extras.lang.scala" },
            { import = "lazyvim.plugins.extras.lang.docker" },
            { import = "lazyvim.plugins.extras.lang.json" },
            { import = "lazyvim.plugins.extras.lang.yaml" },
            { import = "lazyvim.plugins.extras.lang.markdown" },
            { import = "lazyvim.plugins.extras.lang.toml" },

            -- Disable Mason (Nix provides all LSPs/formatters)
            { "mason-org/mason.nvim", enabled = false },
            { "mason-org/mason-lspconfig.nvim", enabled = false },

            -- Your custom plugin overrides
            { import = "plugins" },

            -- Treesitter: Nix handles grammars, disable ensure_installed
            { "nvim-treesitter/nvim-treesitter", build = "", opts = { ensure_installed = {} } },
          },
          rocks = { enabled = false },
          pkg = { enabled = false },
          install = { missing = false },
          change_detection = { enabled = false },
          checker = { enabled = false },
          lockfile = vim.fn.stdpath("data") .. "/lazy-lock.json",
          performance = {
            rtp = {
              -- lazy.nvim resets the runtimepath, so Nix-built parsers and queries must be listed here
              paths = {
                "${treesitterGrammars}",
                "${pkgs.vimPlugins.nvim-treesitter}/runtime",
              },
              disabled_plugins = {
                "gzip",
                "tarPlugin",
                "tohtml",
                "tutor",
                "zipPlugin",
              },
            },
          },
        })
      '';
  };

  # Symlink lua config directory - writable, instant iteration without rebuild.
  # Points at the local clone of this repo; path comes from nixConfig.repoPath in
  # modules/home-manager/repo-path.nix, which also checks the target on activation.
  xdg.configFile."nvim/lua" = {
    source = config.lib.file.mkOutOfStoreSymlink "${config.nixConfig.repoPath}/modules/home-manager/programs/nvim/lua";
    recursive = true;
  };
}
