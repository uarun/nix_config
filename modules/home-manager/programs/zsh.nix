{
  config,
  lib,
  pkgs,
  hostname ? "",
  ...
}:
let
  hostZshrcPath = ../../../hosts/${hostname}/zshrc;
  hasHostZshrc = hostname != "" && builtins.pathExists hostZshrcPath;
in
{
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    dotDir = "${config.xdg.configHome}/zsh";

    localVariables = {
      LANG = "en_US.UTF-8";
      DEFAULT_USER = "${config.home.username}";
    };

    history = {
      extended = true; # ... Save timestamps into history file
      save = 500000; # ... Save 500K lines of history to disk (SAVEHIST)
      size = 500000; # ... Keep 500K lines in memory (HISTSIZE); must be >= save or SAVEHIST is silently clipped
      share = true; # ... Share history between zsh sessions
      expireDuplicatesFirst = true;
      ignoreSpace = true;
    };

    historySubstringSearch.enable = true;

    shellAliases = {
      ls = "ls --color=auto -F -h";
      l = "eza --icons --git-ignore --git -F --extended";
      ll = "eza --icons --git-ignore --git -F --extended -l";
      lt = "eza --icons --git-ignore --git -F --extended -T";
      llt = "eza --icons --git-ignore --git -F --extended -l -T";
      clear = "printf '\\033[H\\033[2J'";

      hmclean = "nix-collect-garbage --delete-older-than 30d; nix store optimise";

    }
    # ... Union
    // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      hmswitch = "home-manager switch --flake github:uarun/nix_config#$(id -un)@$(hostname -s):x86_64-linux";
    }
    // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      dwswitch = "sudo darwin-rebuild switch --flake ${config.nixConfig.repoPath}/.#$(id -un)@$(scutil --get LocalHostName):aarch64-darwin";
      dwswitch_trace = "sudo darwin-rebuild switch --flake ${config.nixConfig.repoPath}/.#$(id -un)@$(scutil --get LocalHostName):aarch64-darwin --show-trace";
      dwfixcache = "rm -f ~/.cache/nix/fetcher-cache-v4.sqlite && rm -rf ~/.cache/nix/eval-cache-v6 && echo 'Nix fetcher and eval caches cleared. Re-run dwswitch.'";
      dwclean = "sudo nix-env --delete-generations +7 --profile /nix/var/nix/profiles/system; sudo nix-collect-garbage --delete-older-than 30d; nix store optimise";
      dwupdate = "nix flake update --flake ${config.nixConfig.repoPath} && /opt/homebrew/bin/brew update && dwswitch && /opt/homebrew/bin/brew upgrade && /opt/homebrew/bin/brew upgrade --cask --greedy && dwshowupdates";
      dwshowupdates = ''zsh -c "nix store diff-closures /nix/var/nix/profiles/system-*-link(om[2]) /nix/var/nix/profiles/system-*-link(om[1])"'';
      dwfix = "sudo /nix/var/nix/profiles/system/activate"; # ... Re-activate current system profile (fast recovery after macOS update breaks /run symlink)
    };

    envExtra = ''
      source ${../dotfiles/init_nix.sh}
      export RUSTFLAGS="-L${pkgs.libiconv}/lib"
    '';

    initContent = lib.mkMerge [
      # Enable powerlevel10k instant prompt; must stay at the top of .zshrc
      (lib.mkBefore ''
        if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
          source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
        fi
      '')
      ''
        source ${../dotfiles/p10k.zsh}
        source ${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k/powerlevel10k.zsh-theme

        set -o vi
        bindkey -v

        #... Clear screen without wiping tmux scrollback
        clear-screen-no-scrollback() { printf '\033[H\033[2J'; zle reset-prompt }
        zle -N clear-screen-no-scrollback

        #... Key bindings
        bindkey '^L' clear-screen-no-scrollback
        bindkey '^a' beginning-of-line
        bindkey '^e' end-of-line

        # j/k do partial searches when there is already text in play, rather than
        # stepping through history. Up/down get the same behaviour from
        # historySubstringSearch above.
        bindkey -M vicmd 'k' up-line-or-search
        bindkey -M vicmd 'j' down-line-or-search
        bindkey -M vicmd '/' history-incremental-pattern-search-backward      # default is vi-history-search-backward
        bindkey -M vicmd '?' vi-history-search-backward                       # default is vi-history-search-forward

        source ${../dotfiles/lscolors.sh}

        ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
          #... Deliberately purge a cask plus its preferences/caches; homebrew.nix only
          #... uninstalls. `brew uninstall --zap` is irreversible, has no --dry-run, and
          #... may remove files shared with other applications, so show what is installed
          #... and require an explicit confirmation before deleting anything.
          dwzap() {
            if [[ $# -eq 0 ]]; then
              echo "usage: dwzap <cask> [cask...]" >&2
              return 2
            fi

            echo "About to run: brew uninstall --zap --cask $*"
            echo "This removes each cask's app plus its preferences, caches and support data."
            echo "Homebrew may also remove files shared with other applications."
            echo
            local cask
            for cask in "$@"; do
              echo "--- $cask ---"
              brew list --cask "$cask" 2>/dev/null || echo "(not installed, or unknown cask)"
            done
            echo

            local reply
            read -r "reply?Type 'zap' to proceed: "
            if [[ $reply != zap ]]; then
              echo "Aborted. Nothing was removed."
              return 1
            fi

            brew uninstall --zap --cask "$@"
          }
        ''}

        #... Host-specific config (from git)
        ${lib.optionalString hasHostZshrc (builtins.readFile hostZshrcPath)}

        #... Local overrides (untracked)
        [[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
      ''
      #... macOS: point ssh at the homelab guarded user agent, which hl-unlock
      #... starts and hl-lock stops. It must come last so nothing replaces it.
      #... GitHub keys use their own agent (see ssh.nix).
      (lib.mkAfter (
        lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
          export SSH_AUTH_SOCK="$HOME/.local/state/homelab/user.sock"
        ''
      ))
    ];

    profileExtra = ''
      ${lib.optionalString pkgs.stdenvNoCC.hostPlatform.isLinux "[[ -e /etc/profile ]] && source /etc/profile"}
    '';

    oh-my-zsh = {
      enable = true;
      #... Not on macOS: an agent there would hold keys that any process could
      #... sign with, and SSH_AUTH_SOCK belongs to the homelab user agent.
      plugins = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ "ssh-agent" ];
      #... ssh-add output after the p10k instant prompt triggers its console-output warning
      extraConfig = ''
        zstyle :omz:plugins:ssh-agent quiet yes
      '';
    };

  };
}
