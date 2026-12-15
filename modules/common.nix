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
      nerd-fonts.fira-code
      nerd-fonts.inconsolata
      nerd-fonts.iosevka
      nerd-fonts.iosevka-term
      nerd-fonts.jetbrains-mono
      nerd-fonts.monofur
      nerd-fonts.symbols-only
      nerd-fonts.ubuntu-mono
      nerd-fonts.victor-mono
      (callPackage ../packages/fonts/iosevka-quill.nix { }) # ... "Iosevka Quill", built from a private build plan
      inter
      vista-fonts # ... Adding this mainly for Consolas (this needs allowUnfree to be set to true)
    ];
  };
}
