{ lib, pkgs, ... }:
let
  hyperframes = pkgs.callPackage ../../../packages/node/hyperframes.nix { };

  #... The upstream core set. figma, remotion-to-hyperframes and slideshow are also available.
  skills = [
    "hyperframes"
    "hyperframes-cli"
    "hyperframes-registry"
    "media-use"
    "reverse-any-video"
    "style-sampling"
  ];
in
lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
  home.packages = [ hyperframes ];

  #... The CLI wrapper sets this too; this covers the skills' own scripts and npx runs.
  home.sessionVariables.HYPERFRAMES_NO_TELEMETRY = "1";

  #... Claude Code skills, from the same release as the CLI.
  home.file = lib.genAttrs' skills (
    name: lib.nameValuePair ".claude/skills/${name}" { source = "${hyperframes.skills}/${name}"; }
  );
}
