_:
let
  cask = name: {
    inherit name;
    greedy = true;
  };
in
{
  #... All things Homebrew go here
  homebrew = {
    enable = true; # ... nix-darwin to manage installing/updating/uprading Homebrew taps
    onActivation = {
      autoUpdate = false;
      # ... `dwupdate` owns upgrades; switching the system does not upgrade casks behind your back
      upgrade = false;
      cleanup = "uninstall"; # ... "uninstall" removes undeclared packages but keeps their data; use `dwzap <cask>` to purge data deliberately
    };
    global = {
      brewfile = true;
      autoUpdate = false;
    };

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
    casks = map cask [
      "blender"
      "brave-browser"
      "caffeine"
      "chromium" # ... For puppeteer/agent-browser
      "citrix-workspace"
      "codex"
      "grok-build-app" # ... Cursor; Homebrew renamed the cask from "cursor"
      "discord"
      "disk-inventory-x"
      "flux-app" # ... f.lux
      "ghostty"
      "gpg-suite-no-mail"
      "hammerspoon"
      "keepassxc"
      "libreoffice"
      "lm-studio"
      "macfuse" # ... Required by veracrypt for mounting volumes
      "microsoft-teams"
      "notion"
      "obsidian"
      "ollama-app"
      "openmtp"
      "openusage"
      "osaurus"
      "raycast"
      "supacode" # ... Worktree coding agents command center
      "superwhisper"
      "syncthing-app" # ... TODO: Look into moving this to homemanager
      "tor-browser"
      "utm"
      "veracrypt"
      "xquartz"
      "yubico-authenticator"
      "zed"
      "zen"
      "zoom"
    ];
  };
}
