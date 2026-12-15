# Nix Configuration Flake

A declarative Nix flake-based configuration system for managing macOS (Darwin) and Linux systems using Nix Darwin and Home Manager.

## Overview

This project provides a unified, declarative approach to system configuration across multiple platforms:

- macOS (Darwin): System-level configuration via Nix Darwin
- Linux: User-level configuration via Home Manager
- Cross-platform: Shared modules and profiles work across both platforms
- Host-specific: Each machine can have its own configuration while sharing common modules

## Directory Structure

```
├── flake.nix                 #... Main flake definition with dynamic host discovery
├── flake.lock                #... Nix flake lock file
├── statix.toml               #... statix lint configuration
├── .editorconfig             #... Shell formatting options for shfmt
├── stylua.toml               #... Lua formatting options for stylua
├── .github/workflows/        #... CI lint/eval and weekly flake-input update
├── docs/                     #... Project context, architecture and troubleshooting notes
├── hosts/                    #... Host-specific configurations
│   ├── Melbourne/            #... Darwin host (macOS)
│   │   ├── config.nix        #... Host configuration (username, system, modules)
│   │   ├── system.nix        #... Host-specific macOS settings (DNS, Colima service)
│   │   ├── home.nix          #... Host-specific Home Manager settings (SSH agent)
│   │   └── zshrc             #... Host-specific Zsh configuration
│   └── bifrost/              #... Linux host
│       ├── config.nix        #... Host configuration
│       └── zshrc             #... Host-specific Zsh configuration
├── modules/                  #... Reusable configuration modules
│   ├── common.nix            #... Shared configuration for Darwin hosts
│   ├── nixpkgs.nix           #... Nixpkgs configuration
│   ├── primaryUser.nix       #... User account setup
│   ├── darwin/               #... macOS-specific modules
│   │   ├── core.nix          #... Core Darwin system configuration
│   │   ├── homebrew.nix      #... Homebrew integration and GUI applications (casks)
│   │   └── preferences.nix   #... macOS system preferences
│   └── home-manager/         #... User environment modules
│       ├── default.nix       #... Home Manager entry point
│       ├── aliases.nix       #... Shell aliases
│       ├── repo-path.nix     #... Local clone path option and activation check
│       ├── nix-daemon-config.nix #... Work sandbox config helper
│       ├── dotfiles/         #... Dotfile templates
│       └── programs/         #... Program-specific configurations
│           ├── zsh.nix       #... Zsh shell configuration
│           ├── git.nix       #... Git configuration
│           ├── neovim.nix    #... Neovim editor setup
│           ├── nvim/         #... Live-edited Neovim Lua config
│           ├── claude-code.nix #... Claude Code statusline link
│           ├── claude-code/  #... Statusline script and scenario tests
│           ├── hyperframes.nix #... HyperFrames CLI and Claude Code skills
│           └── ...           #... Other program configs
├── packages/                 #... Custom Nix packages (node, icp, fonts, atlassian)
├── scripts/                  #... Repo helper scripts (lint, package update check, tldr cache)
└── profiles/                 #... Configuration profiles
    ├── personal.nix          #... Personal profile (Darwin)
    └── home-manager/         #... Home Manager profiles
        ├── personal.nix      #... Personal user profile
        └── work.nix          #... Work user profile
```

## Key Concepts

### Host Configurations

Each host (machine) gets its own directory under `hosts/` containing:
- `config.nix`: Defines username, system architecture, and extra modules
- Optional host-specific files (like `zshrc` for shell configuration)

The system automatically detects whether to create a Darwin or Home Manager configuration based on the `system` field ending in `-darwin` or `-linux`.

### Modules

- Common modules: Shared by all Darwin hosts (fonts, basic packages). Linux hosts get their fonts and packages from the Home Manager modules
- Darwin modules: macOS-specific (system preferences, GUI apps)
- Home Manager modules: User environment (shell, editors, CLI tools)

### Profiles

Profiles provide high-level configuration presets:
- Darwin profiles: System-level settings and applications
- Home Manager profiles: User-level applications and settings

## Usage

### Prerequisites

- Nix with flakes enabled
- For macOS: Xcode command line tools
- For Linux: A Linux distribution with Nix support

#### Linux Host Setup (for Neovim module)

The Neovim module uses `mkOutOfStoreSymlink` for instant Lua config editing without rebuild. This requires:

1. **A clone at the expected path** - activation fails if the clone or a live-edit target is missing, because a symlink into a missing path leaves Neovim without its Lua config or the Claude Code statusline without its script. The path defaults per platform in `modules/home-manager/repo-path.nix`: `~/repos/nix_config` on Linux, `~/nix_config` on macOS. Clone there, or override `nixConfig.repoPath`. The same path drives the `dwswitch`/`dwupdate` aliases and is checked once for all out-of-store symlinks.

2. **Home directory traverse permission** - Nix sandbox build users must be able to follow symlinks into your home:
   ```bash
   chmod o+x /home/$USER
   ```

3. **Corporate proxy SSL** - If behind a proxy that intercepts HTTPS, the Nix daemon needs a CA bundle that includes both Mozilla and corporate CAs. Create a systemd override:
   ```bash
   sudo mkdir -p /etc/systemd/system/nix-daemon.service.d
   sudo tee /etc/systemd/system/nix-daemon.service.d/override.conf <<EOF
   [Service]
   Environment="NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt"
   EOF
   sudo systemctl daemon-reload
   sudo systemctl restart nix-daemon
   ```
   Ensure `/etc/ssl/certs/ca-certificates.crt` contains both standard and corporate CAs (e.g., via `update-ca-certificates` after adding corporate certs to `/usr/local/share/ca-certificates/`).

4. **Nix daemon sandbox path (work profile)** - The work profile adds `extra-sandbox-paths = /opt/certs/combined_certs.pem` to `/etc/nix/nix.conf` and restarts `nix-daemon` on activation. This needs `sudo`, so interactive switches prompt normally. A non-interactive switch (no TTY and no passwordless sudo) skips the step and prints the commands to run manually. To apply it yourself:
   ```bash
   echo 'extra-sandbox-paths = /opt/certs/combined_certs.pem' | sudo tee -a /etc/nix/nix.conf
   sudo systemctl restart nix-daemon
   ```

### Adding a New Host

1. **Create host directory:**
   ```bash
   mkdir hosts/YourHostName
   ```

2. **Create config.nix:**
   ```nix
   # hosts/YourHostName/config.nix
   {
     username = "yourusername";
     system = "aarch64-darwin";  # or "x86_64-linux"
     extraModules = [
       ../../profiles/personal.nix  # Linux hosts use ../../profiles/home-manager/personal.nix
       # Add other modules as needed
     ];
   }
   ```

3. **Optional: Add host-specific configuration:**
   ```bash
   # Create hosts/YourHostName/zshrc for host-specific shell config
   echo "# Host-specific Zsh configuration" > hosts/YourHostName/zshrc
   ```

4. **Commit and build:**
   ```bash
   git add hosts/YourHostName/
   nix build .#darwinConfigurations."$(id -un)@YourHostName:aarch64-darwin".system
   # Linux: nix build .#homeConfigurations."$(id -un)@YourHostName:x86_64-linux".activationPackage
   ```

### Building Configurations

#### macOS (Darwin)
```bash
# Build and switch (requires sudo)
sudo nix run nix-darwin -- switch --flake .#$(id -un)@$(scutil --get LocalHostName):aarch64-darwin

# Or build first, then switch
nix build .#darwinConfigurations."$(id -un)@$(scutil --get LocalHostName):aarch64-darwin".system
sudo ./result/sw/bin/darwin-rebuild switch --flake .#$(id -un)@$(scutil --get LocalHostName):aarch64-darwin
```

Convenient aliases are available in the Zsh configuration:
- `dwswitch`: Switch Darwin configuration
- `dwupdate`: Update and switch Darwin configuration
- `dwclean`: Clean up old generations

#### Linux (Home Manager)

Linux hosts deploy from the pushed GitHub flake, not the local working tree. Commit and push before switching.

```bash
# Switch Home Manager configuration
home-manager switch --flake github:uarun/nix_config#$(id -un)@$(hostname -s):x86_64-linux
```

To test uncommitted changes, point at the local checkout explicitly:

```bash
home-manager switch --flake .#$(id -un)@$(hostname -s):x86_64-linux
```

Convenient alias:
- `hmswitch`: Switch Home Manager configuration

### Convenient Aliases

The Zsh configuration includes helpful aliases for common Nix operations:

**Darwin (macOS) aliases:**
- `dwswitch`: Switch Darwin configuration (`sudo darwin-rebuild switch --flake .#$(id -un)@$(scutil --get LocalHostName):aarch64-darwin`)
- `dwswitch_trace`: Switch with verbose tracing
- `dwupdate`: Update flake inputs and switch configuration
- `dwclean`: Clean up old system generations and optimize store
- `dwshowupdates`: Show changes between system generations
- `dwzap`: Deliberately purge a cask plus its preferences, caches and support data. `homebrew.nix` only uninstalls, so this is the manual escape hatch. It is irreversible and Homebrew may remove files shared with other applications, so it lists the cask's artifacts and asks for confirmation first.

**Home Manager (Linux) aliases:**
- `hmswitch`: Switch Home Manager configuration from the pushed flake (`home-manager switch --flake github:uarun/nix_config#$(id -un)@$(hostname -s):x86_64-linux`)

**Linux and macOS aliases:**
- `hmclean`: Clean up old packages and optimize Nix store. On macOS it also removes your own Home Manager generations, which `dwclean` does not.

**Other commands:**
- `tldr-update`: Refresh the tealdeer cache using `curl`. Tealdeer's own `auto_update` is disabled on Linux because it bundles Mozilla's CA store and fails behind a corporate proxy, so this is the only way to refresh the cache there.

### AI Coding Agents

#### Claude Code

Claude Code is installed imperatively with its native installer at `~/.local/bin/claude` (a symlink into `~/.local/share/claude/versions/`). It is not pinned in Nix because it self-updates. Reinstall on a new machine with:

```bash
curl -fsSL https://claude.ai/install.sh | bash
```

`cc` is an alias for `claude`.

The status line script is managed by Home Manager as an out-of-store link at `~/.claude/scripts/cc-statusline-v2.sh` (source `modules/home-manager/programs/claude-code/statusline.sh`). Claude Code rewrites `~/.claude/settings.json` itself, so that file stays unmanaged. It needs this entry:

```json
{
  "statusLine": {
    "type": "command",
    "command": "~/.claude/scripts/cc-statusline-v2.sh",
    "refreshInterval": 30
  }
}
```

The script needs `jq`, which Home Manager provides. Its scenario tests (with assertions) live in `modules/home-manager/programs/claude-code/statusline-tests/` and run as part of `scripts/lint.sh` and CI:

```bash
bash modules/home-manager/programs/claude-code/statusline-tests/run.sh
```

#### HyperFrames skills

On macOS, Home Manager installs the HyperFrames CLI and links matching Claude Code skills into `~/.claude/skills/`: `hyperframes`, `hyperframes-cli`, `hyperframes-registry`, `media-use`, `reverse-any-video`, and `style-sampling`. The skills come from the same release as the CLI (declared in `modules/home-manager/programs/hyperframes.nix`), and `HYPERFRAMES_NO_TELEMETRY=1` is exported. Do not run `hyperframes skills update`; it copies skills into every agent directory it finds. Upgrade steps are in `packages/node/UPGRADING.md`.

#### kiro-cli

`kiro-cli` is installed imperatively from the Kiro CLI app (`/Applications/Kiro CLI.app`) and symlinked at `~/.local/bin/kiro-cli`. It is not managed by Nix. The tmux status line and the Neovim AI-terminal keymaps (`<leader>at`, `<leader>ah`) handle Claude Code and `kiro-cli` panes specially.

### Available Configurations

List all available configurations:
```bash
# Darwin configurations
nix eval --impure '.#darwinConfigurations' --apply 'builtins.attrNames'

# Home Manager configurations
nix eval --impure '.#homeConfigurations' --apply 'builtins.attrNames'
```

### Current Hosts

- **Melbourne**: macOS (aarch64-darwin) - Personal development machine
- **bifrost**: Linux (x86_64-linux) - Work development environment

The flake attribute for your current machine is `.#$(id -un)@$(scutil --get LocalHostName):aarch64-darwin` on macOS or `.#$(id -un)@$(hostname -s):x86_64-linux` on Linux, as in the `dwswitch` and `hmswitch` aliases. On macOS do not use `hostname -s`: when the system HostName is unset it returns the name the network assigns, which can differ in case from the flake attribute. Do not build the system string from `uname -m`: macOS prints `arm64`, not `aarch64`.

## Configuration Examples

### Darwin Host (macOS)
```nix
# hosts/MyMacBook/config.nix
{
  username = "arun";
  system = "aarch64-darwin";
  extraModules = [
    ../../profiles/personal.nix          # Darwin system profile
  ];
}
```

### Linux Host
```nix
# hosts/MyLinuxBox/config.nix
{
  username = "arun";
  system = "x86_64-linux";
  extraModules = [
    ../../profiles/home-manager/personal.nix  # User profile
  ];
}
```

### Custom Profile
```nix
# profiles/home-manager/custom.nix
{ ... }: {
  programs.git.settings = {
    user.name = "Custom User";
    user.email = "custom@example.com";
  };
}
```

## Development

### Testing Changes
```bash
# Run the full lint/format/test suite used by CI
bash scripts/lint.sh

# Evaluate all hosts without building
nix flake check --no-build --all-systems

# Update flake inputs
nix flake update

# Clean up old generations
nix-collect-garbage
```

CI (`.github/workflows/ci.yml`) runs the lint suite and host evaluation on every push and pull request. A weekly workflow runs `nix flake update`, evaluates every host with `nix flake check`, and opens a pull request only if that passes. GitHub does not run `ci.yml` on that pull request because the workflow opens it with `GITHUB_TOKEN`, so the evaluation step in the update workflow is its only check.

### Adding New Modules

1. Program module: Create `modules/home-manager/programs/newprogram.nix`
2. System module: Create `modules/darwin/newsystem.nix` or `modules/common.nix`
3. Import in appropriate default.nix: Add the new module to the imports list

## Jupyter Notebooks

Both hosts get a global Python 3 environment with Jupyter Notebook, JupyterLab and a starter set of data libraries (numpy, pandas, polars, pyarrow, matplotlib, seaborn, plotly, duckdb). It is declared in `modules/home-manager/default.nix`.

```bash
jupyter notebook          # Classic UI
jupyter lab               # JupyterLab
jupyter kernelspec list   # Show installed kernels
```

The Nix environment is read-only, so `pip install` into it fails. Add a library to the `python3.withPackages` list, or use a per-project kernel. Keep heavy or fast-moving stacks such as torch in per-project `uv` or `pixi` environments.

### uv and the Nix Python

`~/.config/uv/uv.toml` sets `python-preference = "only-managed"`. uv then uses only the Pythons it downloads to `~/.local/share/uv/python` and never builds a venv on the Nix `python3`. A venv that points at `/nix/store` breaks after a Python update and garbage collection. Each Python version is downloaded once.

### Imperative kernels

The kernels below are not managed by Nix. They write kernelspecs to `~/Library/Jupyter/kernels` (macOS) or `~/.local/share/jupyter/kernels` (Linux). On a rebuilt machine, run the commands again.

**Per-project Python kernel:**

```bash
# Throwaway Jupyter with a project's dependencies
uv run --with jupyter jupyter notebook

# Register a project environment as a named kernel for the global Jupyter
uv add --dev ipykernel
uv run python -m ipykernel install --user --name myproject
```

The kernel uses the project's `.venv/bin/python`, so it works for as long as that `.venv` exists. Do not register a kernel from `uv run --with ipykernel`. That interpreter is in a temporary uv cache environment, and `uv cache prune` or `uv cache clean` breaks the kernel.

**Scala kernels (Almond):**

```bash
cs launch --use-bootstrap almond:0.14.5 --scala 3.8.1 -- --install --id scala3 --display-name "Scala 3"
cs launch --use-bootstrap almond:0.14.5 --scala 2.13.18 -- --install --id scala213 --display-name "Scala 2.13"
```

Use Scala 3 by default. Scala 2.13 is a fallback. Notebooks pull libraries with `import $ivy`.

Pin both Scala versions. A bare `--scala 3` resolves the newest Scala 3 release, which can be newer than the newest one Almond supports. The kernel then fails on every cell with `NoClassDefFoundError: dotty/tools/dotc/config/JavaPlatform$`. To list the Scala 3 versions Almond supports, run `cs complete-dep sh.almond:scala-kernel_3.`. To list the Almond releases for one Scala version, run `cs complete-dep sh.almond:scala-kernel_3.8.1:`. To upgrade, run the commands again with new versions and `--force` after `--install`.

**PyFlink kernel:** PyFlink supports Python 3.9 to 3.12 only, so it uses its own uv environment on Python 3.12. Keep the `apache-flink` version the same as the nixpkgs `flink` version (2.3.0).

```bash
mkdir -p ~/.local/share/pyflink && cd ~/.local/share/pyflink
uv venv --python 3.12 .venv
echo 'setuptools<81' > build-constraints.txt
uv pip install --python .venv --build-constraint build-constraints.txt "apache-flink==2.3.0" ipykernel
.venv/bin/python -m ipykernel install --user --name pyflink --display-name "PyFlink 2.3 (3.12)"
```

The build constraint is needed because `apache-flink` depends on `apache-beam` 2.61.0, which has no wheel for this platform and is built from source. The build imports `pkg_resources`, which setuptools 81 and later no longer include. PyFlink 2.3.0 runs on the Nix JDK 21.

### Flink from Scala

Flink 2.x has no Scala API. In an Almond notebook, use `import $ivy` to add the Flink 2.3.0 Java artifacts (`flink-streaming-java`, `flink-clients`, and the Table API artifacts), then use the Java API. Artifact names have no `_2.12` suffix. PyFlink and Almond both start an embedded local cluster, so you do not need a Flink install. Add `flink-runtime-web` to get the web UI on port 8081.

**Status: not working yet.** With Flink added through `import $ivy`, job submission fails with `ClassNotFoundException` for Flink's own operator classes, such as `SimpleUdfStreamOperatorFactory`. Without user jars, the embedded cluster deserializes the job with the JVM system classloader, which cannot see jars that `import $ivy` adds. Setting the thread context classloader does not help. Possible fixes, not yet tested: a separate Flink kernel with the Flink jars on the kernel classpath, or setting `pipeline.classpaths`. Until one works, use PyFlink in notebooks.

Other known problems:

- A lambda defined in a REPL cell can capture Almond's cell wrapper and fail with `NotSerializableException`. Define operator functions as top-level objects or explicit serializable classes.
- The Java `TypeExtractor` often needs a `.returns(...)` type hint for Scala lambdas.
- Flink on JDK 17+ needs its `--add-opens` and `--add-exports` JVM options. If a job fails with `InaccessibleObjectException`, reinstall the kernel with those options as `cs launch --java-opt` flags, or install a separate Flink kernel id.

### Behind the bifrost proxy

- `uv` needs the corporate CA (`SSL_CERT_FILE` or `UV_NATIVE_TLS=1`) for PyPI and for the CPython download from GitHub.
- `cs` (coursier) uses the JVM trust store, so you may need to import the corporate CA into it.

### Notebooks in git

For a repository that commits notebooks, pair each `.ipynb` with a `.py` file using `jupytext --set-formats ipynb,py:percent notebook.ipynb`, or strip outputs with `nbstripout`. Either keeps diffs readable.

## Troubleshooting

### Common Issues

- Path resolution errors: Ensure relative paths in config.nix use `../../` to reach the flake root
- Missing required fields: config.nix must have `username`, `system`, and `extraModules`
- Invalid system: System must end with `-darwin` or `-linux`
- Host-specific files: zshrc and other host files are automatically included if they exist

### Debug Commands
```bash
# Show available configurations
nix flake show

# Check flake evaluation
nix flake check

# Build with verbose output
nix build .#darwinConfigurations."$(id -un)@$(scutil --get LocalHostName):aarch64-darwin".system --show-trace
```

## Contributing

1. Follow the existing directory structure
2. Test configurations on appropriate platforms
3. Update documentation for new features
4. Commit host-specific changes separately from shared modules
