#!/usr/bin/env bash
# Check for available updates to custom packages (npm- and GitHub-sourced)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_DIR="$(cd "$SCRIPT_DIR/../packages" && pwd)"

#... Fail loudly on missing credentials rather than reporting every GitHub-sourced
#... package as "not found", which reads like "no new release".
if ! command -v gh >/dev/null 2>&1; then
    echo "error: gh is not installed; GitHub-sourced packages cannot be checked" >&2
    exit 1
fi
if ! gh auth status >/dev/null 2>&1 && [ -z "${GH_TOKEN:-}" ]; then
    echo "error: gh is not authenticated. Run 'gh auth login' or set GH_TOKEN." >&2
    exit 1
fi

ERR_FILE=$(mktemp)
trap 'rm -f "$ERR_FILE"' EXIT

#... Read one quoted Nix attribute value, or print nothing when the attr is absent.
#... POSIX classes rather than \s, and -oE rather than -oP: BSD grep (macOS) has no
#... \s and no -P at all. The trailing `|| true` keeps a missing attr from tripping
#... `set -e` through pipefail, so callers can handle the empty case themselves.
attr_value() {
    grep -oE "^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"[^\"]+\"" "$2" | head -1 | sed 's/.*"\(.*\)"/\1/' || true
}

while IFS= read -r nix_file; do
    pname=$(attr_value pname "$nix_file")
    current=$(attr_value version "$nix_file")

    if [ -z "$pname" ] || [ -z "$current" ]; then
        continue
    fi

    repo=""
    if grep -q 'github\.com/.*/releases' "$nix_file"; then
        #... Release-tarball source: derive owner/repo from the download URL.
        repo=$(grep -oE 'github\.com/[^/]+/[^/]+' "$nix_file" | head -1 | cut -d/ -f2-)
    elif grep -q 'fetchFromGitHub' "$nix_file"; then
        #... fetchFromGitHub source: no URL to scrape, so read the owner/repo attrs.
        owner=$(attr_value owner "$nix_file")
        name=$(attr_value repo "$nix_file")
        if [ -n "$owner" ] && [ -n "$name" ]; then
            repo="$owner/$name"
        fi
    fi

    if [ -n "$repo" ]; then
        origin="$repo"
        endpoint="releases/latest"
        filter=".tag_name"
        #... Monorepo tag (<pname>@X.Y.Z): releases/latest may be another package's
        #... release, so take the newest stable release carrying this package's prefix.
        if grep -qE 'tag = ".*@' "$nix_file"; then
            endpoint="releases?per_page=100"
            filter="[.[] | select(.prerelease | not) | select(.tag_name | startswith(\"$pname@\"))][0].tag_name // empty"
        fi
        if ! latest=$(gh api "repos/$repo/$endpoint" --jq "$filter" 2>"$ERR_FILE"); then
            err=$(head -1 "$ERR_FILE")
            printf "! %s: %s (GitHub query failed: %s)\n" "$pname" "$current" "${err:-unknown error}"
            continue
        fi
        #... Normalise tags: some repos use vX.Y.Z, monorepos use <pname>@X.Y.Z.
        latest=${latest#"$pname"@}
        latest=${latest#v}
    elif ! grep -q 'registry\.npmjs\.org' "$nix_file"; then
        #... Neither GitHub nor npm (e.g. a vendor download): npm view would query an
        #... unrelated package of the same name.
        printf "? %s: %s (not from npm or GitHub; check manually)\n" "$pname" "$current"
        continue
    else
        #... npm source: pname is the published package name.
        origin="npm"
        if ! latest=$(npm view "$pname" version 2>"$ERR_FILE"); then
            err=$(grep -m1 'npm error' "$ERR_FILE" || true)
            printf "! %s: %s (npm query failed: %s)\n" "$pname" "$current" "${err:-unknown error}"
            continue
        fi
    fi

    if [ -z "$latest" ]; then
        printf "! %s: %s (no version reported by %s)\n" "$pname" "$current" "$origin"
    elif [ "$current" = "$latest" ]; then
        printf "  %s: %s (up to date)\n" "$pname" "$current"
    else
        printf "* %s: %s -> %s\n" "$pname" "$current" "$latest"
    fi
done < <(find "$PACKAGES_DIR" -name '*.nix' | sort)
