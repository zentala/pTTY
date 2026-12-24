# pTTY status bar: one clickable tab per console, plus Menu (F11) and Help (F12).
# Pure tmux formats, no #() scripts, so redraws never flicker.

set -g status on
set -g status-position bottom
set -g status-justify left
set -g status-style 'fg=colour250,bg=colour234'
# 0.2.1 set these two; they would override the style after an upgrade.
set -gu status-bg
set -gu status-fg

# Tab colours follow the running program, which tmux does not announce as an
# event, so the bar has to be re-evaluated on a timer. tmux only repaints the
# line when the result differs.
set -g status-interval 2

# A program that rings the terminal bell in a console you are not looking at
# marks that tab. AI CLIs use the bell to say "I need you".
set -g monitor-bell on
set -g bell-action any
set -g visual-bell off

# --- One tab ---------------------------------------------------------------
# Expanded inside #{S:}, so every #{session_*} and #{pane_*} below belongs to
# the console being drawn. States, in order of precedence:
#   here     cyan block    the console you are in
#   bell     amber block   the program rang the bell
#   busy     green text    something other than a shell is running
#   idle     grey text     waiting at the shell prompt
# A fifth look, asleep, is drawn by the layout below for a missing console.
# While the manager or the help covers a console, that tool has the cyan block and
# the console under it only cyan text: one block says what you look at. popup.sh keeps
# " <client>=<view> " in @ptty_popup for every open popup;
# -o leaves the popups that are open while this file is read again.
set -goq @ptty_popup ''
set -g @ptty_menu_open '#{m:* #{client_name}=manager *,#{@ptty_popup}}'
set -g @ptty_help_open '#{m:* #{client_name}=help *,#{@ptty_popup}}'
set -g @ptty_shells '^-?(ba|z|fi|da|k|a|)sh$'
set -g @ptty_state '#{?#{==:#{session_name},#{client_session}},here,#{?#{m:*!*,#{session_alerts}},bell,#{?#{m/r:#{@ptty_shells},#{pane_current_command}},idle,busy}}}'
set -g @ptty_tab_style '#{?#{==:#{E:@ptty_state},here},#{?#{||:#{E:@ptty_menu_open},#{E:@ptty_help_open}},#[fg=colour39],#[fg=colour16]#[bg=colour39]}#[bold],#{?#{==:#{E:@ptty_state},bell},#[fg=colour16]#[bg=colour214]#[bold],#{?#{==:#{E:@ptty_state},busy},#[fg=colour114]#[bold],#[fg=colour246]}}}'
# Icons need a Nerd Font, so `ptty set icons off` puts plain characters in their
# place: @ptty_icons is on or off. What fits: the logo, ten tabs, Menu and Help take 73
# columns, and 93 with an icon on every tab. Ten program names of 8 letters take 90 more,
# and a user@host of 20 letters 22. So 205 columns hold it all.
set -g @ptty_logo '#{?#{==:#{@ptty_icons},on},󰢩,>_}'
set -g @ptty_menu_icon '#{?#{==:#{@ptty_icons},on},󱫋,≡}'
set -g @ptty_help_icon '#{?#{==:#{@ptty_icons},on},󰲊,?}'
set -g @ptty_tab_icon '#{?#{&&:#{==:#{@ptty_icons},on},#{e|>=:#{client_width},93}},󰢩 ,}'
# From 160 columns, or 205 with icons, also name the running program. Under 70 (phones):
# digits only. Below 163, ten names of 8 letters would cut Menu, so there they have 7.
set -g @ptty_names '#{e|>=:#{client_width},#{?#{==:#{@ptty_icons},on},205,160}}'
set -g @ptty_tab_label '#{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}#{s/console-//:session_name}#{?#{&&:#{E:@ptty_names},#{!=:#{m/r:#{@ptty_shells},#{pane_current_command}},1}}, #{?#{e|<:#{client_width},163},#{=7:pane_current_command},#{=8:pane_current_command}},}'
set -g @ptty_tab '#[range=user|#{session_name}]#{E:@ptty_tab_style} #{E:@ptty_tab_label} #[default]#[norange]'

# --- Layout ----------------------------------------------------------------
# Tabs live on the left because tmux cuts the right side first when a terminal
# is too narrow. A console that does not exist keeps its tab, drawn as asleep
# (darkest text); its key or a click starts it.
set -g status-left-length 300
set -g status-left '#[fg=colour39]#[bold]#{?#{e|<:#{client_width},70},, #{E:@ptty_logo} pTTY }#[default]'
set -ga status-left '#{?#{m:* console-1 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-1},#{E:@ptty_tab},}},#[range=user|console-1]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}1 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-2 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-2},#{E:@ptty_tab},}},#[range=user|console-2]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}2 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-3 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-3},#{E:@ptty_tab},}},#[range=user|console-3]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}3 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-4 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-4},#{E:@ptty_tab},}},#[range=user|console-4]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}4 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-5 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-5},#{E:@ptty_tab},}},#[range=user|console-5]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}5 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-6 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-6},#{E:@ptty_tab},}},#[range=user|console-6]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}6 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-7 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-7},#{E:@ptty_tab},}},#[range=user|console-7]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}7 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-8 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-8},#{E:@ptty_tab},}},#[range=user|console-8]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}8 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-9 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-9},#{E:@ptty_tab},}},#[range=user|console-9]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}9 #[default]#[norange]}'
set -ga status-left '#{?#{m:* console-10 *, #{S:#{session_name} }},#{S:#{?#{==:#{session_name},console-10},#{E:@ptty_tab},}},#[range=user|console-10]#[fg=colour239] #{E:@ptty_tab_icon}#{?#{e|<:#{client_width},70},,F}10 #[default]#[norange]}'

set -g status-right-length 100
set -g status-right '#{?#{e|>=:#{client_width},#{?#{==:#{@ptty_icons},on},120,110}},#[fg=colour244]#{USER}@#H  ,}#[range=user|menu]#{?#{E:@ptty_menu_open},#[fg=colour16]#[bg=colour39]#[bold],#[fg=colour255]}#{?#{e|<:#{client_width},70}, ≡ , #{E:@ptty_menu_icon} F11 Menu }#[default]#[norange]#[range=user|help]#{?#{E:@ptty_help_open},#[fg=colour16]#[bg=colour39]#[bold],#[fg=colour255]}#{?#{e|<:#{client_width},70}, ? , #{E:@ptty_help_icon} F12 Help }#[default]#[norange]'

# pTTY shows sessions, not windows.
set -g window-status-format ''
set -g window-status-current-format ''
set -g window-status-separator ''

# Right-click menu, drawn like the popups (tmux 3.4+; -q skips older ones).
set -gq menu-border-lines rounded
set -gq menu-border-style 'fg=colour39'
set -gq menu-selected-style 'fg=colour16,bg=colour39'
