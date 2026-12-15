{
  lib,
  buildNpmPackage,
  fetchurl,
  fetchFromGitHub,
  fetchNpmDeps,
  ffmpeg,
  jq,
  nodejs,
  versionCheckHook,
}:
let
  #... The agent skills are not in the npm tarball, so they come from the same release tag.
  skillsSrc =
    version:
    fetchFromGitHub {
      owner = "heygen-com";
      repo = "hyperframes";
      tag = "v${version}";
      sparseCheckout = [ "skills" ];
      hash = "sha256-CZDN1Tm4sImB3DTr/2kaChdU2qxSw+Qzsh+WG3UjO3M=";
    };
in
buildNpmPackage (finalAttrs: {
  pname = "hyperframes";
  version = "0.10.40";

  #... The npm tarball ships the prebuilt CLI; only its runtime dependencies are installed here.
  src = fetchurl {
    url = "https://registry.npmjs.org/hyperframes/-/hyperframes-${finalAttrs.version}.tgz";
    hash = "sha256-4XaD3VIux7X/7vEfkdrx6E1ZkNSfc8THQGN7A+J91to=";
  };

  inherit nodejs;
  nativeBuildInputs = [ jq ];

  #... The lockfile is generated without the dev dependencies (see UPGRADING.md),
  #... and npm ci requires package.json to match it.
  postPatch = ''
    jq 'del(.devDependencies, .scripts)' package.json > package.json.tmp
    mv package.json.tmp package.json
    cp ${./hyperframes/package-lock.json} package-lock.json
  '';

  npmDeps = fetchNpmDeps {
    name = "hyperframes-${finalAttrs.version}-npm-deps";
    src = ./hyperframes;
    hash = "sha256-3iovY80jZxc2g9S3QxQUu03aGQXXc8pOo0rc7JMvF9A=";
  };

  dontNpmBuild = true;
  npmFlags = [ "--ignore-scripts" ];

  #... Nix owns the version and the skills, so turn off self-update and the skill
  #... installer that `init` runs, which writes to every agent directory it finds.
  makeWrapperArgs = [
    "--suffix PATH : ${lib.makeBinPath [ ffmpeg ]}"
    "--set-default HYPERFRAMES_NO_TELEMETRY 1"
    "--set-default HYPERFRAMES_NO_UPDATE_CHECK 1"
    "--set-default HYPERFRAMES_SKIP_SKILLS 1"
  ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.skills = "${skillsSrc finalAttrs.version}/skills";

  meta = {
    description = "Make videos with code and AI agents: write HTML, render MP4";
    homepage = "https://github.com/heygen-com/hyperframes";
    license = lib.licenses.asl20;
    mainProgram = "hyperframes";
    platforms = with lib.platforms; linux ++ darwin;
  };
})
