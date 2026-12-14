#!/bin/sh
# tmux session/window picker built on sesh + fzf. Bound to <prefix> f.
#
#   ^t  running tmux sessions (default)   ^a  everything sesh knows
#   ^x  zoxide directories                ^w  windows in every session
#   ^d  kill the highlighted session or window
#
# fzf calls back into this script with: list <mode>, relist, preview <line>,
# kill <line>. PICKER_POPUP overrides how fzf opens (default: a tmux popup);
# handy for testing outside a popup.

set -u

dir=$(cd "$(dirname "$0")" && pwd)
self=$dir/$(basename "$0")
win_icon=$(printf '\356\255\277') # nf-cod-window (U+EB7F)

# one prompt per mode; relist maps fzf's current prompt back to its mode
p_all='⚡  '
p_tmux='🪟  '
p_zoxide='📁  '
p_windows='🗔  '

# "<icon> session:index  window name  dir" for every window
list_windows() {
	tmux list-windows -a \
		-F '#{session_name}:#{window_index}  #{window_name}  #{b:pane_current_path}' |
		while IFS= read -r line; do
			printf '\033[35m%s\033[39m %s\n' "$win_icon" "$line"
		done
}

list() {
	case $1 in
	all) sesh list --icons -d ;; # -d: a running session also listed via zoxide/config shows once
	zoxide) sesh list -z --icons ;;
	windows) list_windows ;;
	*) sesh list -t --icons ;;
	esac
}

current_mode() {
	case ${FZF_PROMPT:-} in
	"$p_all") echo all ;;
	"$p_zoxide") echo zoxide ;;
	"$p_windows") echo windows ;;
	*) echo tmux ;;
	esac
}

# prints the session:index of a window line; fails for any other line.
# tmux session names can't contain ':', so the first ':' ends the session.
window_target() {
	case $1 in
	"$win_icon "*)
		rest=${1#"$win_icon "}
		after=${rest#*:}
		printf '%s:%s\n' "${rest%%:*}" "${after%%[!0-9]*}"
		;;
	*) return 1 ;;
	esac
}

preview() {
	if target=$(window_target "$1"); then
		tmux capture-pane -ep -t "$target"
	else
		sesh preview "$1"
	fi
}

kill_entry() {
	if target=$(window_target "$1"); then
		tmux kill-window -t "$target"
	else
		tmux kill-session -t "${1#* }" # drop the sesh icon
	fi
}

pick() {
	sel=$(list tmux | "$dir/fzf-latte" ${PICKER_POPUP:---tmux center,80%,70%} \
		--no-sort --ansi \
		--border-label ' sesh ' --prompt "$p_tmux" \
		--header '  ^a all  ^t tmux  ^x zoxide  ^w windows  ^d kill' \
		--bind 'tab:down,btab:up' \
		--bind "ctrl-a:change-prompt($p_all)+reload('$self' list all)" \
		--bind "ctrl-t:change-prompt($p_tmux)+reload('$self' list tmux)" \
		--bind "ctrl-x:change-prompt($p_zoxide)+reload('$self' list zoxide)" \
		--bind "ctrl-w:change-prompt($p_windows)+reload('$self' list windows)" \
		--bind "ctrl-d:execute-silent('$self' kill {})+reload('$self' relist)" \
		--preview-window 'right:55%' --preview "'$self' preview {}") || exit 0
	[ -n "$sel" ] || exit 0

	if target=$(window_target "$sel"); then
		tmux switch-client -t "$target"
	else
		sesh connect "$sel"
	fi
}

case ${1:-} in
list) list "${2:-tmux}" ;;
relist) list "$(current_mode)" ;;
preview) preview "$2" ;;
kill) kill_entry "$2" ;;
*) pick ;;
esac
