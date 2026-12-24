#!/bin/bash
# Lost connection: the client dies without saying goodbye.
. /tmp/ptty-demo/env.sh
kill -9 $(in_demo tmux list-clients -F '#{client_pid}')
