#!/usr/bin/env bash
# Claude Code status line v2.
# Quiet when things are healthy, loud when something needs attention.
# One jq call, git status cached for 5s. Always two rows, each with a
# left-aligned and a right-aligned group:
#   1. model, context                 ...  PR, folder + git
#   2. last question you asked        ...  prompt cache, weekly limit
# Each row drops its lowest-priority segments when it doesn't fit $COLUMNS;
# the last question is truncated to whatever space is left.
# Calm gauges are drawn only in wide terminals (>= 110 usable columns).

export LC_ALL="${LC_ALL:-en_US.UTF-8}"
ESC=$'\e'
RST="${ESC}[0m"
DIM="${ESC}[38;5;245m"
ACC="${ESC}[38;5;74m"
GRN="${ESC}[32m"
YEL="${ESC}[38;5;214m" # amber, used for every warning
RED="${ESC}[31m"
SEP="${DIM} · ${RST}"

input=$(cat)
command -v jq >/dev/null 2>&1 || {
    echo "statusline: jq not found"; exit 0
}

# Unit separator keeps empty fields in place.
IFS=$'\x1f' read -r model effort fast agent style tp cwd wt \
    pr_num pr_url pr_state pr_kind ctx_pct ctx_k \
    has_cache c_warm c_ttl c_exp c_hit c_recache c_causes wk_pct wk_reset \
    < <(printf '%s' "$input" | jq -r '
        def s: if . == null then "" else tostring end;
        def pct: if . == null then "" else (. + 0.5 | floor | tostring) end;
        [ (.model.display_name // .model.id // "?" | sub(" context\\)"; ")")),
          (.effort.level | s),
          (if .fast_mode == true then "1" else "" end),
          (.agent.name | s),
          (.output_style.name | s),
          (.transcript_path | s),
          ((.workspace.current_dir // .cwd) | s),
          (.worktree.name | s),
          (.pr.number | s), (.pr.url | s), (.pr.review_state | s), (.pr.kind | s),
          # Context percentage of the full window, then tokens in context in k.
          # Since Claude Code 2.1.336, used_percentage counts against the
          # auto-compact window (about 400k of 1M on Opus 5.5 with
          # autoCompactWindow "auto"), so it is not used: the percentage is
          # total_input_tokens / context_window_size, as the changelog suggests.
          # Tokens fall back to the input-side sum of current_usage.
          (.context_window as $c
            | ($c.total_input_tokens // 0) as $tot
            | (($c.current_usage // {}) | (.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0)) as $cur
            | (if $tot > 0 then $tot else $cur end) as $t
            | (if $t > 0 and ($c.context_window_size // 0) > 0 then $t * 100 / $c.context_window_size else null end | pct),
              (if $t > 0 then ($t / 1000 + 0.5 | floor | tostring) else "" end)),
          (if .prompt_cache then "1" else "" end),
          (.prompt_cache.warm | s),
          (.prompt_cache.ttl | s),
          (.prompt_cache.expires_at | s),
          (.prompt_cache.hit_ratio | if . == null then "" else (. * 100 | pct) end),
          (.prompt_cache.recache_tokens_if_cold | if . == null then "" else (. / 1000 | pct) end),
          ((.prompt_cache.last_miss_cause.causes // []) | map(gsub("_"; " ")) | join(", ")),
          (.rate_limits.seven_day.used_percentage | pct),
          (.rate_limits.seven_day.resets_at | s)
        ] | join("\u001f")')

now=$(date +%s)
cols=${COLUMNS:-$(tput cols 2>/dev/null || echo 120)}
avail=$((cols - 4))
wide=0
((avail >= 110)) && wide=1

# ---------- helpers ----------

# Segments: row (1 identity, 2 budgets), priority (higher survives), styled text, visible width.
S_ROW=() S_SIDE=() S_PRI=() S_TXT=() S_PLAIN=() S_LEN=() S_SHORT=() S_SHORT_PLAIN=()
add() { # row side(L|R) pri styled plain [extra_width]
    S_ROW+=("$1")
    S_SIDE+=("$2")
    S_PRI+=("$3")
    S_TXT+=("$4")
    S_PLAIN+=("$5")
    S_LEN+=($((${#5} + ${6:-0})))
    S_SHORT+=("") S_SHORT_PLAIN+=("")
}
short() { # styled plain: shorter form for the segment just added, used before dropping anything
    local i=$((${#S_ROW[@]} - 1))
    S_SHORT[i]=$1 S_SHORT_PLAIN[i]=$2
}

init_cache_dir() { # sets CACHE_DIR to a per-user 0700 directory; forks only when it must create it
    if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "$XDG_RUNTIME_DIR" ]]; then
        CACHE_DIR="$XDG_RUNTIME_DIR/cc-statusline"
    elif [[ -n "${XDG_CACHE_HOME:-}" ]]; then
        CACHE_DIR="$XDG_CACHE_HOME/cc-statusline"
    elif [[ -n "${HOME:-}" ]]; then
        CACHE_DIR="$HOME/.cache/cc-statusline"
    else
        # Shared temp dir: the cache sits directly under it, so no
        # intermediate directory is created with default permissions.
        CACHE_DIR="${TMPDIR:-/tmp}/cc-statusline-$UID"
    fi
    [[ -d "$CACHE_DIR" ]] || (umask 077 && mkdir -p "$CACHE_DIR")
    # Someone else's directory (or a symlink) at that path: use a private
    # throwaway one instead of reading or writing through it.
    if [[ -L "$CACHE_DIR" || ! -O "$CACHE_DIR" ]]; then
        CACHE_DIR=$(mktemp -d)
        trap 'rm -rf "$CACHE_DIR"' EXIT
    fi
}
init_cache_dir

last_question() { # transcript -> last real question you typed, cached until the file grows
    local t=$1 f size msg n
    [[ -f "$t" ]] || return
    f="$CACHE_DIR/msg-$(printf '%s' "$t" | cksum | cut -d' ' -f1)"
    size=$(stat -c %s "$t" 2>/dev/null || stat -f %z "$t" 2>/dev/null)
    if [[ -f "$f" ]] && IFS= read -r line <"$f" && [[ "${line%% *}" == "$size" ]]; then
        printf '%s' "${line#* }"
        return
    fi
    # Read only the end of the transcript; widen the window if the last
    # question is further back (long agentic turns).
    for n in 400 4000 0; do
        if ((n)); then tail -n "$n" "$t"; else cat "$t"; fi | jq -rRn '
            def unhelpful:
                startswith("[Request interrupted") or startswith("[Request cancelled") or . == "";
            [ inputs | fromjson? | objects
              | select(.type == "user" and (.isMeta | not) and (.isSidechain | not))
              | .message.content
              | if type == "string" then .
                elif type == "array" then [.[] | select(.type == "text") | .text] | join(" ")
                else "" end
              | gsub("<(system-reminder|command-[a-z]+|local-command-[a-z]+)>[\\s\\S]*?</[^>]+>"; "")
              | gsub("<[^>]+>"; "")
              | gsub("\\s+"; " ") | ltrimstr(" ") | rtrimstr(" ")
              | select(unhelpful | not)
            ] | last // ""' 2>/dev/null >"$f.msg"
        msg=$(cat "$f.msg")
        [[ -n "$msg" ]] && break
    done
    rm -f "$f.msg"
    printf '%s %s\n' "$size" "$msg" >"$f"
    printf '%s' "$msg"
}

gauge() { # pct -> 5-cell bar
    local n=5 f i out=""
    f=$((($1 * n + 50) / 100))
    ((f > n)) && f=$n
    ((f < 0)) && f=0
    for ((i = 0; i < n; i++)); do
        if ((i < f)); then out+="▰"; else out+="▱"; fi
    done
    printf '%s' "$out"
}

ttl_secs() {
    case "$1" in
        *h) echo $((${1%h} * 3600)) ;;
        *m) echo $((${1%m} * 60)) ;;
        *s) echo "${1%s}" ;;
    esac
}

fmt_left() { if (($1 >= 60)); then echo "$(($1 / 60))m"; else echo "${1}s"; fi; }

fmt_ts() { date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2"; }

when() { # epoch -> "15:40" if within a day, else weekday
    if (($1 - now < 86400)); then fmt_ts "$1" %H:%M; else fmt_ts "$1" %a; fi
}

link() { # url styled-text -> OSC 8 hyperlink
    printf '%s' "${ESC}]8;;$1${ESC}\\$2${ESC}]8;;${ESC}\\"
}

effort_styled() {
    case "$1" in
        low) printf '%s' "${ESC}[38;2;150;108;30m$1$RST" ;;
        medium) printf '%s' "${ESC}[38;2;44;122;57m$1$RST" ;;
        high) printf '%s' "${ESC}[38;2;87;105;247m$1$RST" ;;
        xhigh) printf '%s' "${ESC}[38;2;135;0;255m$1$RST" ;;
        max)
            local rb=('255;0;0' '255;127;0' '218;165;32' '0;160;0' '0;120;255' '150;0;255') i out=""
            for ((i = 0; i < ${#1}; i++)); do out+="${ESC}[38;2;${rb[i % 6]}m${1:i:1}"; done
            printf '%s' "$out$RST"
            ;;
        *) printf '%s' "$DIM$1$RST" ;;
    esac
}

git_info() { # dir -> "branch dirty ahead behind", cached 5s per directory
    local dir=$1 f m
    f="$CACHE_DIR/$(printf '%s' "$dir" | cksum | cut -d' ' -f1)"
    if [[ -f "$f" ]]; then
        # GNU stat first: on GNU, -f means --file-system.
        m=$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f" 2>/dev/null)
        if ((now - m < 5)); then
            cat "$f"; return
        fi
    fi
    git -C "$dir" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null | awk '
        /^# branch.oid /  { o = substr($3, 1, 7) }
        /^# branch.head / { h = $3 }
        /^# branch.ab /   { a = substr($3, 2); b = substr($4, 2) }
        !/^#/             { n++ }
        END { if (h == "") exit; if (h == "(detached)") h = o; printf "%s %d %s %s\n", h, n, a, b }
    ' >"$f.$$" && mv "$f.$$" "$f"
    cat "$f" 2>/dev/null
}

# ---------- segments (each side keeps the order they are added in) ----------

# Row 1, left: model, effort, fast mode
txt="$ACC$model$RST" plain="$model" extra=0
[[ -n "$effort" ]] && {
    txt+=" $(effort_styled "$effort")"
    plain+=" $effort"
}
[[ -n "$fast" ]] && {
    txt+=" ⚡"
    plain+=" ⚡"
    extra=1
}
add 1 L 9 "$txt" "$plain" "$extra"

# Row 1, left: context window, shown once there is a token count, never dropped.
# Thresholds are token counts, not percentages, so they hold for any window size:
# green under 250k, amber from 250k ("handoff soon"), red from 350k ("handoff now").
if [[ -n "$ctx_k" ]]; then
    plain="${ctx_k}k${ctx_pct:+ $ctx_pct%}" hint=""
    if ((ctx_k >= 350)); then
        col=$RED hint="now"
    elif ((ctx_k >= 250)); then
        col=$YEL hint="soon"
    else
        col=$GRN
    fi
    long="$plain${hint:+ handoff $hint}"
    add 1 L 11 "$col$long$RST" "$long"
    # Narrow terminals: "handoff soon" -> "soon", so the folder can stay.
    [[ -n "$hint" ]] && short "$col$plain $hint$RST" "$plain $hint"
fi

# Row 1, left: agent and non-default output style
extras=""
[[ -n "$agent" ]] && extras+="agent:$agent"
if [[ -n "$style" && "$style" != "default" && "$style" != "Default" ]]; then
    extras+="${extras:+ }style:$style"
fi
[[ -n "$extras" ]] && add 1 L 4 "$DIM$extras$RST" "$extras"

# Row 1, right: pull request / merge request
if [[ -n "$pr_num" ]]; then
    pre="#"
    [[ "$pr_kind" == "mr" ]] && pre="!"
    case "$pr_state" in
        approved) col=$GRN st="✓ approved" ;;
        changes_requested) col=$RED st="✗ changes requested" ;;
        pending) col=$YEL st="• review" ;;
        draft) col=$DIM st="draft" ;;
        *) col=$DIM st="" ;;
    esac
    plain="$pre$pr_num${st:+ $st}"
    txt="$col$plain$RST"
    [[ -n "$pr_url" ]] && txt=$(link "$pr_url" "$txt")
    add 1 R 6 "$txt" "$plain"
fi

# Row 1, right: directory (clickable) + git
if [[ -n "$cwd" ]]; then
    dir=$(basename "$cwd")
    txt=$(link "file://${cwd// /%20}" "📁 $DIM$dir$RST")
    plain="📁 $dir"
    [[ -n "$wt" ]] && {
        txt+="$DIM ⎇$wt$RST"
        plain+=" ⎇$wt"
    }
    if [[ -d "$cwd" ]]; then
        read -r br dirty ahead behind <<<"$(git_info "$cwd")"
        if [[ -n "$br" ]]; then
            g="$br"
            ((dirty > 0)) && g+=" ●$dirty"
            ((${ahead:-0} > 0)) && g+="↑$ahead"
            ((${behind:-0} > 0)) && g+="↓$behind"
            txt+=" $DIM$g$RST"
            plain+=" $g"
        fi
    fi
    add 1 R 7 "$txt" "$plain" 1 # emoji is two columns wide
fi

# Row 2, right: prompt cache
if [[ -n "$has_cache" ]]; then
    rem=""
    [[ -n "$c_exp" ]] && rem=$((c_exp - now))
    total=$(ttl_secs "$c_ttl")
    if [[ "$c_warm" == "true" && (-z "$rem" || "$rem" -gt 0) ]]; then
        col=$DIM pri=8 plain="cache"
        if [[ -n "$rem" ]]; then
            if [[ -n "$total" ]] && ((total > 0)); then
                if ((rem * 5 < total)); then
                    col=$YEL pri=10 plain+=" $(gauge $((rem * 100 / total))) $(fmt_left "$rem")"
                elif ((wide)); then
                    plain+=" $(gauge $((rem * 100 / total))) $(fmt_left "$rem")"
                else
                    plain+=" $(fmt_left "$rem")"
                fi
            else
                plain+=" $(fmt_left "$rem")"
            fi
        else
            plain+=" warm"
        fi
        if [[ -n "$c_hit" ]] && ((c_hit < 80)); then
            col=$YEL pri=10 plain+=" hit $c_hit%"
        fi
    else
        col=$RED pri=10 plain="cache ○ cold"
        [[ -n "$c_recache" ]] && plain+=", re-caches ${c_recache}k"
        [[ -n "$c_causes" ]] && plain+=", miss: $c_causes"
    fi
    add 2 R "$pri" "$col$plain$RST" "$plain"
fi

# Row 2, right: weekly limit, with a pace projection
if [[ -n "$wk_pct" ]]; then
    col=$DIM pri=8 alert=0 tail=""
    if ((wk_pct >= 100)); then
        col=$RED alert=1
        [[ -n "$wk_reset" ]] && tail=" → resets ~$(when "$wk_reset")"
    elif [[ -n "$wk_reset" ]]; then
        elapsed=$((now - (wk_reset - 604800)))
        if ((elapsed > 3600 && wk_pct > 0)); then
            out=$((now + (100 - wk_pct) * elapsed / wk_pct))
            if ((out < wk_reset)); then
                col=$YEL alert=1 tail=" → out ~$(when "$out")"
            fi
        fi
        ((wk_pct >= 90)) && {
            col=$RED
            alert=1
        }
    fi
    if ((alert || wide)); then plain="7d $(gauge "$wk_pct") $wk_pct%$tail"; else plain="7d $wk_pct%"; fi
    ((alert)) && pri=10
    add 2 R "$pri" "$col$plain$RST" "$plain"
fi

# Row 2, left: the last question you asked (fills whatever space is left)
question=$(last_question "$tp")

# ---------- layout ----------

# Truncate plain text to a visible width, adding an ellipsis.
fit_text() { if ((${#1} > $2)); then printf '%s…' "${1:0:$(($2 - 1))}"; else printf '%s' "$1"; fi; }

render_row() { # row width [flex-text] [flex-priority]
    local row=$1 width=$2 flex=$3 fpri=${4:-0} L=() R=() keep i min drop lw rw need room pad left="" right=""
    # The question is capped at flex_max characters and kept at least 6 columns
    # away from the right-hand group, so it never runs into the cache segment.
    local flex_min=12 flex_max=60 gap=6 prefix="💬 " prefix_w=3
    for i in "${!S_ROW[@]}"; do
        [[ "${S_ROW[i]}" == "$row" ]] || continue
        if [[ "${S_SIDE[i]}" == L ]]; then L+=("$i"); else R+=("$i"); fi
    done
    while :; do
        lw=-3 rw=-3
        for i in "${L[@]}"; do lw=$((lw + S_LEN[i] + 3)); done
        for i in "${R[@]}"; do rw=$((rw + S_LEN[i] + 3)); done
        ((lw < 0)) && lw=0
        ((rw < 0)) && rw=0
        need=$((lw + rw))
        [[ -n "$flex" ]] && need=$((need + prefix_w + flex_min + (lw > 0 ? 3 : 0)))
        # Space between the left and right groups.
        if [[ $rw -gt 0 && -n "$flex" ]]; then
            need=$((need + gap))
        elif [[ $rw -gt 0 && $lw -gt 0 ]]; then
            need=$((need + 2))
        fi
        ((need <= width)) && break
        # Shorten before dropping: swap in the first available short form.
        local swapped=""
        for i in "${L[@]}" "${R[@]}"; do
            [[ -n "${S_SHORT_PLAIN[i]}" ]] || continue
            S_TXT[i]=${S_SHORT[i]} S_PLAIN[i]=${S_SHORT_PLAIN[i]} S_LEN[i]=${#S_SHORT_PLAIN[i]}
            S_SHORT_PLAIN[i]="" swapped=1
            break
        done
        [[ -n "$swapped" ]] && continue
        # Drop the lowest-priority item (flex text included; later one on ties).
        min=99 drop=""
        [[ -n "$flex" ]] && {
            min=$fpri
            drop=flex
        }
        for i in "${L[@]}" "${R[@]}"; do ((S_PRI[i] <= min)) && {
            min=${S_PRI[i]}
            drop=$i
        }; done
        [[ -z "$drop" ]] && break
        if [[ "$drop" == flex ]]; then
            flex=""; continue
        fi
        ((${#L[@]} + ${#R[@]} <= 1)) && break
        keep=()
        for i in "${L[@]}"; do [[ "$i" != "$drop" ]] && keep+=("$i"); done
        L=("${keep[@]}")
        keep=()
        for i in "${R[@]}"; do [[ "$i" != "$drop" ]] && keep+=("$i"); done
        R=("${keep[@]}")
    done
    # A lone segment still too wide (e.g. a cold cache with long miss causes):
    # truncate its plain text, keeping its leading color.
    if ((need > width && ${#L[@]} + ${#R[@]} == 1)); then
        local over=$((need - width)) col=""
        i=${L[0]:-${R[0]}}
        [[ "${S_TXT[i]}" =~ ^($ESC\[[0-9\;]*m) ]] && col=${BASH_REMATCH[1]}
        S_TXT[i]="$col$(fit_text "${S_PLAIN[i]}" $((${#S_PLAIN[i]} - over)))$RST"
        S_LEN[i]=$((S_LEN[i] - over))
        if ((${#L[@]})); then lw=${S_LEN[i]}; else rw=${S_LEN[i]}; fi
        flex=""
    fi
    for i in "${L[@]}"; do left+="${left:+$SEP}${S_TXT[i]}"; done
    for i in "${R[@]}"; do right+="${right:+$SEP}${S_TXT[i]}"; done
    if [[ -n "$flex" ]]; then
        room=$((width - lw - rw - prefix_w - (lw > 0 ? 3 : 0) - (rw > 0 ? gap : 0)))
        ((room > flex_max)) && room=$flex_max
        flex="$prefix$(fit_text "$flex" "$room")"
        left+="${left:+$SEP}$flex"
        lw=$((lw + (lw > 0 ? 3 : 0) + prefix_w + ${#flex} - ${#prefix}))
    fi
    [[ -z "$left$right" ]] && return
    if [[ -n "$right" ]]; then
        pad=$((width - lw - rw))
        ((pad < 0)) && pad=0 # printf treats a negative width as left-justify
        printf '%s%*s%s\n' "$left" "$pad" "" "$right"
    else
        printf '%s\n' "$left"
    fi
}

render_row 1 "$avail"
render_row 2 "$avail" "$question" 5
