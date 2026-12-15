#!/usr/bin/env bash
# shellcheck disable=SC2016  # jq filters use $now; single quotes are intentional
# Runs ../statusline.sh against named scenarios and asserts key segments.
# Usage: W=100 ./run.sh   (W = terminal width, default 160)
D=$(cd "$(dirname "$0")" && pwd)
S="$D/../statusline.sh"
now=$(date +%s)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Deterministic git fixture: branch main, clean, no upstream.
REPO="$tmp/nix_config"
mkdir -p "$REPO"
git -C "$REPO" init -q -b main
git -C "$REPO" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m init

# Directory outside any git checkout.
PLAIN="$tmp/plain-dir"
mkdir -p "$PLAIN"

base=$(jq -cn --arg tp "$D/t-short.jsonl" --arg cwd "$REPO" --argjson now "$now" '{
  model:{display_name:"Opus 5.5"}, effort:{level:"high"}, transcript_path:$tp,
  workspace:{current_dir:$cwd},
  context_window:{used_percentage:30, context_window_size:1000000,
    current_usage:{input_tokens:2000, cache_creation_input_tokens:8000, cache_read_input_tokens:110000}},
  prompt_cache:{warm:true, ttl:"1h", expires_at:($now+3120), hit_ratio:0.94, misses:1, recache_tokens_if_cold:120000},
  rate_limits:{seven_day:{used_percentage:20, resets_at:($now+5*86400)}}}')
tag() { perl -pe 's/\e\]8;;[^\e]*\e\\//g; s/\e\[32m(.*?)\e\[0m/[green:$1]/g; s/\e\[38;5;214m(.*?)\e\[0m/[amber:$1]/g; s/\e\[31m(.*?)\e\[0m/[red:$1]/g; s/\e\[[0-9;]*m//g'; }

fail=0
check() { # name output needles... (prefix a needle with ~ to require absence)
    local name=$1 out=$2 needle
    shift 2
    for needle in "$@"; do
        if [[ "$needle" == "~"* ]]; then
            if [[ "$out" == *"${needle#~}"* ]]; then
                printf 'FAIL: %s: unexpected %s\n' "$name" "${needle#~}" >&2
                fail=1
            fi
        elif [[ "$out" != *"$needle"* ]]; then
            printf 'FAIL: %s: missing %s\n' "$name" "$needle" >&2
            fail=1
        fi
    done
}

run() { # name width jq-filter
    local name=$1 w=$2 f=$3
    printf '\n### %s  (%s cols)\n' "$name" "$w"
    jq -c --argjson now "$now" "$f" <<<"$base" | COLUMNS=$w bash "$S" | tag
}

check_case() { # name width jq-filter needles...
    local name=$1 w=$2 f=$3 out
    shift 3
    out=$(run "$name" "$w" "$f")
    printf '%s\n' "$out"
    check "$name" "$out" "$@"
}

W=${W:-160}
check_case "1 healthy, start of week" "$W" '.' \
    "Opus 5.5 high" "[green:120k 12%]" "📁 nix_config main" \
    "💬 why does the cache bar turn amber near expiry?" "cache ▰▰▰▰▱" "7d ▰▱▱▱▱ 20%"
check_case "2 context amber (250k, 25% of 1M)" "$W" '.context_window.used_percentage=63 | .context_window.current_usage.cache_read_input_tokens=240000' \
    "[amber:250k 25% handoff soon]"
check_case "3 context red (360k, 36% of 1M) + fast + PR approved" "$W" '.context_window.used_percentage=90 | .context_window.current_usage.cache_read_input_tokens=350000 | .fast_mode=true | .pr={number:142,url:"https://github.com/x/y/pull/142",review_state:"approved"}' \
    "Opus 5.5 high ⚡" "[red:360k 36% handoff now]" "[green:#142 ✓ approved]"
check_case "4 cache about to expire (8m of 1h left)" "$W" '.prompt_cache.expires_at=($now+530)' \
    "[amber:cache ▰▱▱▱▱ 8m]"
check_case "5 cache hit rate low (61%)" "$W" '.prompt_cache.hit_ratio=0.61' \
    "[amber:cache ▰▰▰▰▱" "hit 61%"
check_case "6 cache cold (flagged), with causes" "$W" '.prompt_cache.warm=false | .prompt_cache.last_miss_cause={causes:["ttl_expired","system_prompt_changed"]}' \
    "[red:cache ○ cold" "re-caches 120k" "miss: ttl expired, system prompt changed"
check_case "7 cache says warm but expires_at passed" "$W" '.prompt_cache.expires_at=($now-30)' \
    "[red:cache ○ cold"
check_case "8 cache 5m ttl, no bar unless wide" 100 '.prompt_cache.ttl="5m" | .prompt_cache.expires_at=($now+210)' \
    "cache 3m" "~[amber:cache"
check_case "9 weekly pace runs out before reset" "$W" '.rate_limits.seven_day={used_percentage:70, resets_at:($now+4*86400)}' \
    "[amber:7d ▰▰▰▰▱ 70% → out ~"
check_case "10 weekly 92% (red)" "$W" '.rate_limits.seven_day={used_percentage:92, resets_at:($now+20*3600)}' \
    "[red:7d ▰▰▰▰▰ 92% → out ~"
check_case "11 weekly 100%, reset in 2 days" "$W" '.rate_limits.seven_day={used_percentage:100, resets_at:($now+2*86400)}' \
    "[red:7d ▰▰▰▰▰ 100% → resets ~"
check_case "12 brand-new session, no cache/limits/usage yet" "$W" 'del(.prompt_cache, .rate_limits) | .context_window={used_percentage:null}' \
    "Opus 5.5 high" "📁 nix_config main" "~cache ▰" "~cache ○" "~7d "
check_case "13 current_usage null, no token count: no context segment" "$W" '.context_window.current_usage=null | .context_window.used_percentage=18' \
    "Opus 5.5 high" "~handoff"
check_case "14 PR changes requested, effort max" "$W" '.effort.level="max" | .pr={number:88,url:"u",review_state:"changes_requested"}' \
    "Opus 5.5 max" "[red:#88 ✗ changes requested]"
check_case "15 GitLab MR draft, agent + style + worktree" "$W" '.pr={number:7,url:"u",review_state:"draft",kind:"mr"} | .agent={name:"reviewer"} | .output_style={name:"Explanatory"} | .worktree={name:"feat-x"}' \
    "!7 draft" "agent:reviewer style:Explanatory" "⎇feat-x"
check_case "16 non-git folder, long question truncated" "$W" ".workspace.current_dir=\"$PLAIN\" | .transcript_path=\"$D/t-long.jsonl\"" \
    "📁 plain-dir" "~nix_config" "Please refactor" "…"
check_case "17 noisy transcript (reminder + interrupt skipped)" "$W" ".transcript_path=\"$D/t-noise.jsonl\"" \
    "💬 real question here" "~noise" "~Request interrupted"
check_case "18 everything alarming" "$W" '.context_window.used_percentage=98 | .context_window.current_usage.cache_read_input_tokens=380000 | .prompt_cache.warm=false | .prompt_cache.last_miss_cause={causes:["ttl_expired"]} | .rate_limits.seven_day={used_percentage:95, resets_at:($now+30*3600)} | .pr={number:142,url:"u",review_state:"pending"}' \
    "[red:390k 39% handoff now]" "[red:cache ○ cold" "miss: ttl expired" \
    "[red:7d ▰▰▰▰▰ 95% → out ~" "[amber:#142 • review]"
check_case "19 tokens but no window size: tokens only" "$W" '.context_window={used_percentage:22, current_usage:{input_tokens:2000, cache_creation_input_tokens:8000, cache_read_input_tokens:80000}}' \
    "[green:90k]"
check_case "20 total_input_tokens wins over current_usage: 160k 16%" "$W" '.context_window={used_percentage:40, context_window_size:1000000, total_input_tokens:160000, current_usage:{input_tokens:2, cache_creation_input_tokens:0, cache_read_input_tokens:100}}' \
    "[green:160k 16%]"
check_case "21 captured 2.1.337 input: 89918 tokens, used_percentage 22 -> 90k 9%" "$W" '.context_window={used_percentage:22, remaining_percentage:78, context_window_size:1000000, total_input_tokens:89918, current_usage:{input_tokens:2, cache_creation_input_tokens:1905, cache_read_input_tokens:88011}}' \
    "[green:90k 9%]"

if ((fail)); then
    echo "statusline tests failed" >&2
    exit 1
fi
echo "statusline: all checks passed"
