#!/bin/sh
# fzf window picker for one session. Bound to <prefix> w, which passes the
# current session name. Windows are picked by index, since names repeat
# (several "zsh" windows, for example).
#
# PICKER_POPUP overrides how fzf opens (default: a tmux popup); handy for
# testing outside a popup.

set -u

dir=$(cd "$(dirname "$0")" && pwd)
session=${1:?usage: window-picker.sh <session>}

w=$(tmux list-windows -t "=$session" -F '#{window_index}  #{window_name}  #{b:pane_current_path}' |
	"$dir/fzf-latte" ${PICKER_POPUP:---tmux center,60%,50%} \
		--no-sort --ansi --reverse \
		--border-label ' windows ' --prompt '🗔  ' \
		--preview "tmux capture-pane -ep -t '=$session:{1}'" --preview-window 'right:55%' |
	cut -d' ' -f1)

[ -n "$w" ] && tmux select-window -t "=$session:$w"
exit 0
