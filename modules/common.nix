{
  self,
  inputs,
  config,
  pkgs,
  hostname ? "",
  ...
}:
{

  imports = [
    ./primaryUser.nix
    ./nixpkgs.nix
  ];

  programs.zsh.enable = true;

  user = {
    description = "Arun Udayashankar";
    home = "${if pkgs.stdenvNoCC.hostPlatform.isDarwin then "/Users" else "/home"}/${config.user.name}";
  };

  #... Bootstrap home manager using system config
  hmgr = {
    imports = [
      ./home-manager
    ];
  };

  #... Let nix manage home-manager profiles and use global nixpkgs
  home-manager = {
    extraSpecialArgs = { inherit self inputs hostname; };
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
  };

  #... Environment setup
  environment = {
    systemPackages = with pkgs; [
      # standard toolset
      coreutils-full
      findutils
      diffutils
      curl
      wget
      git
      jq

      # helpful shell stuff
      bat
      fzf
      ripgrep

    ];

    shells = with pkgs; [
      bash
      zsh
      fish
    ]; # ... List of acceptable shells in /etc/shells
  };

  #... Install documentation for systemPackages
  documentation.enable = true;

  #... Install Fonts
  fonts = {
    packages = with pkgs; [
      pkgs.nerd-fonts.fira-code
      pkgs.nerd-fonts.inconsolata
      pkgs.nerd-fonts.iosevka
      pkgs.nerd-fonts.iosevka-term
      pkgs.nerd-fonts.jetbrains-mono
      pkgs.nerd-fonts.monofur
      pkgs.nerd-fonts.symbols-only
      pkgs.nerd-fonts.ubuntu-mono
      pkgs.nerd-fonts.victor-mono
      (pkgs.callPackage ../packages/fonts/iosevka-quill.nix { }) # ... "Iosevka Quill", built from a private build plan
      inter
      vista-fonts # ... Adding this mainly for Consolas (this needs allowUnfree to be set to true)
    ];
  };
}
