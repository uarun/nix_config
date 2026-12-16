# Running the repo checks without GitHub Actions

Status: deferred. The GitHub workflows were removed on 2026-12-15. Until one of the options below is built, run the checks by hand before pushing (see "Manual checks" at the end).

## What the workflows did

- `ci.yml` ran on every push to master and every pull request:
  - `nix develop --command bash scripts/lint.sh`
  - `nix flake check --no-build --all-systems --show-trace`
- `update-flake.yml` ran every Monday at 06:00 UTC. It ran `nix flake update`, evaluated every host with `nix flake check --no-build --all-systems`, and opened a pull request on branch `flake-update` only if the evaluation passed.

Cost was not the reason to move: the repo is public, so Actions minutes were free.

## Split the work in two

1. Per-push checks (the old `ci.yml`). A schedule cannot gate a push, so use a pre-push git hook. Git hooks are already managed in `modules/home-manager/programs/git.nix` (the commit-msg hook), so the pre-push hook goes there. It runs `scripts/lint.sh` and `nix flake check --no-build --all-systems`.
2. Weekly flake update (the old `update-flake.yml`). This is the scheduled task. Run it on the Mac or on the coding VM.

## Option A: the Mac (recommended)

A launchd agent in `hosts/Melbourne/system.nix`, next to the existing `colima` agent (`launchd.user.agents`).

The weekly job:

1. Fetch `origin/master` and check it out in a separate worktree, so the job never touches the working copy.
2. Run `nix flake update`.
3. Run `scripts/lint.sh` and `nix flake check --no-build --all-systems`.
4. Run `darwin-rebuild build --flake .#arun@Melbourne:aarch64-darwin`. This builds the real system, which is a stronger check than the eval-only run on Actions.
5. On success, commit to `flake-update` and open a pull request. On failure, show a macOS notification with the log path.

Pros:

- All configuration lives in this repo. No guarded homelab change.
- Builds the Melbourne system, not only evaluates it.

Cons and open questions:

- Runs only when the Mac is awake. launchd runs a missed `StartCalendarInterval` job on wake, but not if the Mac was powered off.
- Pushing unattended. The GitHub SSH key sits in its own guarded agent (`modules/home-manager/programs/ssh.nix`), so an SSH push from launchd may fail. `gh` is logged in through the keychain, so push over HTTPS with `gh` as the credential helper and open the pull request with `gh pr create`. The fallback is to keep a local `flake-update` branch and only notify.
- Optional Claude step: when the build fails after an update, run `claude -p` in the worktree to diagnose and propose a fix. Keep the plain script as the gate; Claude only helps when it fails.

## Option B: the coding VM

A systemd user timer for the `claude` user, added to the `coding_vm` role in `~/gitrepos/homelab`. The role already has a working example: `ansible/roles/coding_vm/tasks/login_status.yml` (`claude-login-status.timer`).

The VM already has Nix, Claude Code and `gh` with a GitHub token.

Pros:

- Runs even when the Mac is asleep or off.

Cons:

- The VM is x86_64 Linux. It can evaluate the darwin configuration but not build it, which is no stronger than the old Actions check.
- `coding_vm` is a guarded path. The change needs a signed commit and an accept through `hl-root run <sha> ansible/playbooks/coding_vm.yml --limit coding`.
- The VM's GitHub token needs write access to `uarun/nix_config`.

## Not considered

`/schedule` creates Claude cloud routines. They run on Anthropic's infrastructure, not on the Mac or the VM.

## Manual checks

Until this is built, run before pushing:

```bash
nix develop --command bash scripts/lint.sh
nix flake check --no-build --all-systems
```

And update inputs by hand:

```bash
nix flake update
nix flake check --no-build --all-systems
```
