{
  username = "arun";
  system = "aarch64-darwin";
  extraModules = [
    ./system.nix
    ../../profiles/personal.nix
    { hmgr.imports = [ ./home.nix ]; }
  ];
}
