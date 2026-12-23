#!/bin/bash
# ~/.tmux-persistent-console/connect.sh - Easy console connection

echo "==================================="
echo "         pTTY CONSOLE MANAGER      "
echo "==================================="
echo ""
echo "Available consoles:"
echo ""

# List sessions with status
tmux ls 2>/dev/null | nl -w2 -s') '

echo ""
echo "Enter console number (1-10) or 'q' to quit: "
read -r choice

case $choice in
    [1-9]|10) exec tmux new-session -A -s "console-$choice" -n main ;;
    q) exit 0 ;;
    *) echo "Invalid choice"; exit 1 ;;
esac
