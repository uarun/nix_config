_: {
  #... All things Homebrew go here
  homebrew = {
    enable = true; # ... nix-darwin to manage installing/updating/uprading Homebrew taps
    onActivation = {
      autoUpdate = false;
      upgrade = true;
      cleanup = "uninstall"; # ... "uninstall" removes undeclared packages but keeps their data; use `dwzap <cask>` to purge data deliberately
    };
    global = {
      brewfile = true;
      autoUpdate = false;
    };

    #... List of Homebrew formula repositories to tap
    taps = [ ];

    #... List of Homebrew Formulae to install
    brews = [
      "beads" # ... provides `bd`; the steveyegge/gastownhall tap formulae are deprecated shims. TODO: Move to homemanager when it's more stable (i.e. less frequent releases)
      "cargo-audit"
      "cliclick"
      "dolt"
      "opencode"
      "gemini-cli"
      "tailscale"
    ];

    #... List of Homebrew Casks to install
    casks = [
      {
        name = "blender";
        greedy = true;
      }
      {
        name = "brave-browser";
        greedy = true;
      }
      {
        name = "caffeine";
        greedy = true;
      }
      {
        name = "chromium";
        greedy = true;
      } # For puppeteer/agent-browser
      {
        name = "citrix-workspace";
        greedy = true;
      }
      {
        name = "codex";
        greedy = true;
      }
      {
        name = "grok-build-app"; # ... Cursor; Homebrew renamed the cask from "cursor"
        greedy = true;
      }
      {
        name = "discord";
        greedy = true;
      }
      {
        name = "disk-inventory-x";
        greedy = true;
      }
      {
        name = "flux-app";
        greedy = true;
      } # f.lux
      {
        name = "ghostty";
        greedy = true;
      }
      {
        name = "gpg-suite-no-mail";
        greedy = true;
      }
      {
        name = "hammerspoon";
        greedy = true;
      }
      {
        name = "keepassxc";
        greedy = true;
      }
      {
        name = "libreoffice";
        greedy = true;
      }
      {
        name = "lm-studio";
        greedy = true;
      }
      {
        name = "macfuse";
        greedy = true;
      } # Required by veracrypt for mounting volumes
      {
        name = "microsoft-teams";
        greedy = true;
      }
      {
        name = "notion";
        greedy = true;
      }
      {
        name = "obsidian";
        greedy = true;
      }
      {
        name = "ollama-app";
        greedy = true;
      }
      {
        name = "openmtp";
        greedy = true;
      }
      {
        name = "openusage";
        greedy = true;
      }
      {
        name = "osaurus";
        greedy = true;
      }
      {
        name = "raycast";
        greedy = true;
      }
      {
        name = "supacode";
        greedy = true;
      } # Worktree coding agents command center
      {
        name = "superwhisper";
        greedy = true;
      }
      {
        name = "syncthing-app";
        greedy = true;
      } # TODO: Look into moving this to homemanager
      {
        name = "tor-browser";
        greedy = true;
      }
      {
        name = "utm";
        greedy = true;
      }
      {
        name = "veracrypt";
        greedy = true;
      }
      {
        name = "xquartz";
        greedy = true;
      }
      {
        name = "yubico-authenticator";
        greedy = true;
      }
      {
        name = "zed";
        greedy = true;
      }
      {
        name = "zen";
        greedy = true;
      }
      {
        name = "zoom";
        greedy = true;
      }
    ];

    #... List of application to install from the offical Mac App Store (using mas)
    masApps = {
    };
  };
}
