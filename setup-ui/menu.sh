#!/usr/bin/env bash
# Draw to stderr, return only selected IDs on stdout.
set -Eeuo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
keys=() labels=() descriptions=() checked=()
template=""
while IFS=$'\t' read -r key default label description; do
    [[ -n "$key" ]] || continue
    keys+=("$key"); labels+=("$label"); descriptions+=("$description")
    if [[ "$default" == true ]]; then checked+=(1); else checked+=(0); fi
    template+="{{ if dig \"$key\" $default . }}$key,{{ end }}"
done < "$repo/manifest/features.tsv"
if command -v chezmoi >/dev/null 2>&1; then
    if ! saved="$(chezmoi execute-template "$template")"; then
        echo "Unable to read existing chezmoi selections." >&2; exit 1
    fi
    for ((i=0; i<${#keys[@]}; i++)); do
        if [[ ",$saved" == *",${keys[i]},"* ]]; then checked[i]=1; else checked[i]=0; fi
    done
fi
[[ -t 0 && -t 2 ]] || { echo "Setup menu requires a terminal; use --plain." >&2; exit 1; }
cursor=0; top=0; count=${#keys[@]}
restore() { printf '\033[0m\033[?25h\033[?1049l' >&2; }
trap restore EXIT
trap 'exit 130' INT TERM HUP
printf '\033[?1049h\033[?25l' >&2
render() {
    local rows cols size visible i line mark pointer note
    size="$(stty size 2>/dev/null || printf '24 80')"
    read -r rows cols <<< "$size"
    if (( rows < 8 )); then rows=8; fi
    if (( cols < 20 )); then cols=20; fi
    visible=$((rows-7)); (( visible > count )) && visible=$count
    (( cursor < top )) && top=$cursor
    (( cursor >= top+visible )) && top=$((cursor-visible+1))
    printf '\033[H\033[2J\033[1;36mDotfiles setup\033[0m\nSelect features for this machine.\n\n' >&2
    for ((i=top; i<top+visible && i<count; i++)); do
        mark=' '; (( checked[i] )) && mark='x'
        pointer='  '; (( i == cursor )) && pointer='> '
        note=""
        if (( i >= 2 && ! checked[0] )); then note=' (Neovim off)'; fi
        line="$pointer[$mark] ${labels[i]}$note"
        if (( i == cursor )); then printf '\033[1;36m%.*s\033[0m\n' "$cols" "$line" >&2
        elif (( i >= 2 && ! checked[0] )); then printf '\033[2m%.*s\033[0m\n' "$cols" "$line" >&2
        else printf '%.*s\n' "$cols" "$line" >&2; fi
    done
    printf '\n%.*s\n' "$cols" "${descriptions[cursor]}" >&2
    printf '%.*s\n' "$cols" "Up/Down or j/k: move | Space: toggle" >&2
    printf '%.*s' "$cols" "Enter: apply | Esc/q: cancel" >&2
}
while :; do
    render
    key=''
    IFS= read -rsn1 key || exit 130
    if [[ "$key" == $'\e' ]]; then
        seq=''
        IFS= read -rsn1 -t 0.12 seq || true
        if [[ "$seq" == '[' || "$seq" == O ]]; then
            IFS= read -rsn1 -t 0.12 seq || true
            case "$seq" in A) key=k;; B) key=j;; *) continue;; esac
        else exit 130; fi
    fi
    case "$key" in
        j) cursor=$(((cursor+1)%count));;
        k) cursor=$(((cursor+count-1)%count));;
        ' ') if (( cursor < 2 || checked[0] )); then checked[cursor]=$((1-checked[cursor])); fi;;
        q|Q) exit 130;;
        '') break;;
    esac
done
selection=""
for ((i=0; i<count; i++)); do
    if (( checked[i] )); then selection+="${keys[i]},"; fi
done
printf '%s\n' "${selection%,}"
