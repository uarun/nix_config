{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  versionCheckHook,
}:
let
  version = "1.4.8";

  #... Prebuilt single-file binary (Bun-compiled) from Atlassian's CDN. The upstream
  #... installer (`bash <(curl -fsSL https://teamwork-graph.atlassian.com/cli/install)`)
  #... downloads exactly this asset into ~/.local/bin, so we skip the installer and
  #... fetch the asset directly. Hashes are the published SHA256SUMS values converted
  #... to SRI; see ../node/UPGRADING.md for the bump flow.
  baseUrl = "https://teamwork-graph.atlassian.com/cli";

  sources = {
    "aarch64-darwin" = {
      asset = "twg-darwin-arm64-v${version}";
      hash = "sha256-XgcY4wr0Q+bGkGcLwJVRmDP1dX6baWPUPU1XxPN2/jU=";
    };
    "x86_64-darwin" = {
      asset = "twg-darwin-x64-v${version}";
      hash = "sha256-dJnvCWcYy0G3l8kX0mAw8H01kQHVEs9RutPU9lzQPA4=";
    };
    "aarch64-linux" = {
      asset = "twg-linux-arm64-v${version}";
      hash = "sha256-sY2BYsVXaNQFZDSlSbNyDKPGX50Fl6G8OHSYZNwBN7A=";
    };
    "x86_64-linux" = {
      asset = "twg-linux-x64-v${version}";
      hash = "sha256-pUj75G+T3Y/5A4pBa2BrG1bhPb3/vfwbKDzgqBxBOBA=";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "twg: unsupported platform ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "twg";
  inherit version;

  src = fetchurl {
    url = "${baseUrl}/${source.asset}";
    inherit (source) hash;
  };

  #... src is a bare executable, not an archive.
  dontUnpack = true;

  #... The JS bundle is appended to the executable and located by offset, so
  #... stdenv's default strip silently breaks it: the stripped binary still runs
  #... but falls through to the embedded Bun runtime, and `twg --version` then
  #... prints Bun's version instead of twg's. versionCheckHook below catches this.
  dontStrip = true;

  #... The Linux asset is dynamically linked against the host's glibc
  #... (libc/libm/libdl/libpthread + /lib64 interpreter), which does not exist on
  #... NixOS and is the wrong glibc elsewhere. Darwin assets need no patching.
  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/twg
    runHook postInstall
  '';

  #... Run the installed binary so a successful build that cannot actually launch
  #... fails here rather than on first use.
  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "--version";
  doInstallCheck = true;

  meta = {
    description = "Atlassian Teamwork Graph CLI (twg) - Rovo/Atlassian context for coding agents";
    homepage = "https://teamwork-graph.atlassian.com/cli";
    license = lib.licenses.unfree;
    mainProgram = "twg";
    platforms = builtins.attrNames sources;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
