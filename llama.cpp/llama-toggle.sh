#!/usr/bin/env bash

set -u

project_dir="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
compose=(docker compose --project-directory "$project_dir" -f "$project_dir/docker-compose.yml")

notify() {
    notify-send --app-name="llama.cpp" "$1" "$2"
}

is_running() {
    [[ -n "$("${compose[@]}" ps --status running -q llama-server 2>/dev/null)" ]]
}

start() {
    if "${compose[@]}" up -d; then
        notify "llama.cpp starting" "The model server is loading in the background."
    else
        notify "llama.cpp error" "Failed to start the model server."
        exit 1
    fi
}

stop() {
    if "${compose[@]}" down; then
        notify "llama.cpp stopped" "The model server has been shut down."
    else
        notify "llama.cpp error" "Failed to stop the model server."
        exit 1
    fi
}

case "${1:-menu}" in
    start)
        start
        ;;
    stop)
        stop
        ;;
    menu)
        status=stopped
        is_running && status=running
        choice="$(zenity --list --title="llama.cpp: $status" \
            --text="Choose an action" --column="Action" \
            "Start llama.cpp" "Stop llama.cpp")"

        case "$choice" in
            "Start llama.cpp") start ;;
            "Stop llama.cpp") stop ;;
        esac
        ;;
    *)
        printf 'Usage: %s [menu|start|stop]\n' "$0" >&2
        exit 2
        ;;
esac
