#!/usr/bin/env bash
# Run every repo lint and formatting check. Used by CI and local dev.
set -euo pipefail

cd "$(dirname "$0")/.."

mapfile -t nix_files < <(git ls-files '*.nix')
mapfile -t sh_files < <(git ls-files '*.sh')
mapfile -t lua_files < <(git ls-files '*.lua')

echo "==> nixfmt"
nixfmt --check "${nix_files[@]}"

echo "==> deadnix"
deadnix --fail "${nix_files[@]}"

echo "==> statix"
statix check .

echo "==> shellcheck"
shellcheck "${sh_files[@]}"

echo "==> shfmt"
shfmt -d "${sh_files[@]}"

echo "==> stylua"
stylua --check "${lua_files[@]}"

#... stylua only sees tracked .lua files, so Lua written inside Nix strings
#... (programs.neovim.initLua) is evaluated for every host and parsed with
#... LuaJIT, the Lua that Neovim runs.
echo "==> neovim initLua syntax"
lua_dir=$(mktemp -d)
trap 'rm -rf "$lua_dir"' EXIT
{
    nix eval --json .#darwinConfigurations --apply \
        'cs: builtins.mapAttrs (_: c: builtins.mapAttrs (_: u: u.programs.neovim.initLua) c.config.home-manager.users) cs'
    nix eval --json .#homeConfigurations --apply \
        'cs: builtins.mapAttrs (_: c: { home = c.config.programs.neovim.initLua; }) cs'
} | jq -s add >"$lua_dir/init-lua.json"
mapfile -t lua_targets < <(jq -r 'paths(type == "string") | join("/")' "$lua_dir/init-lua.json")
for target in "${lua_targets[@]}"; do
    jq -r --arg t "$target" 'getpath($t | split("/"))' "$lua_dir/init-lua.json" >"$lua_dir/init.lua"
    if ! luajit -b "$lua_dir/init.lua" /dev/null; then
        echo "Lua syntax error in programs.neovim.initLua for $target" >&2
        exit 1
    fi
done

echo "==> statusline tests"
bash modules/home-manager/programs/claude-code/statusline-tests/run.sh >/dev/null
