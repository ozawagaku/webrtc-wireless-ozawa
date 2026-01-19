#!/bin/bash

IFACE="$1"
ACTION="$2"

# root権限チェック
if [[ $EUID -ne 0 ]]; then
   echo "Error: This script must be run as root."
   exit 1
fi

if [[ -z "$IFACE" ]]; then
    echo "Error: Interface name is not specified."
    echo "Usage: $0 <interface> {apply|reset} [delay=DELAY] [jitter=JITTER] [loss=LOSS] [rate=RATE] [corrupt=CORRUPT] [duplicate=DUPLICATE] [reorder=REORDER]"
    exit 1
fi

# デフォルト値
DELAY="0ms"
JITTER="0ms"  # 追加
LOSS="0%"
RATE=""
CORRUPT="0%"
DUPLICATE="0%"
REORDER="0%"

# 引数解析
for ARG in "${@:3}"; do
    case $ARG in
        delay=*) DELAY="${ARG#*=}" ;;
        jitter=*) JITTER="${ARG#*=}" ;; # 追加
        loss=*) LOSS="${ARG#*=}" ;;
        rate=*) RATE="${ARG#*=}" ;;
        corrupt=*) CORRUPT="${ARG#*=}" ;;
        duplicate=*) DUPLICATE="${ARG#*=}" ;;
        reorder=*) REORDER="${ARG#*=}" ;;
    esac
done

apply_tc() {
    echo "Applying network settings... Interface: $IFACE"
    
    tc qdisc del dev "$IFACE" root 2> /dev/null

    set -e

    tc qdisc add dev "$IFACE" root handle 1: htb default 1

    if [[ -n "$RATE" ]]; then
        tc class add dev "$IFACE" parent 1: classid 1:1 htb rate "$RATE" ceil "$RATE"
    else
        tc class add dev "$IFACE" parent 1: classid 1:1 htb rate 1000mbit ceil 1000mbit
    fi

    # Netemの実行部分に JITTER を追加
    # delay の後に jitter を並べて渡す
    tc qdisc add dev "$IFACE" parent 1:1 handle 10: netem \
        delay "$DELAY" "$JITTER" \
        loss "$LOSS" \
        corrupt "$CORRUPT" \
        duplicate "$DUPLICATE" \
        reorder "$REORDER"

    set +e

    echo "Successfully applied settings:"
    echo "  Interface: $IFACE"
    echo "  Delay: $DELAY"
    echo "  Jitter: $JITTER" # 表示追加
    echo "  Loss: $LOSS"
    echo "  Rate: ${RATE:-"1000mbit (default)"}"
}

reset_tc() {
    echo "Resetting network settings... Interface: $IFACE"
    tc qdisc del dev "$IFACE" root 2> /dev/null || true
    echo "Network settings for $IFACE have been reset."
}

case "$ACTION" in
    apply) apply_tc ;;
    reset) reset_tc ;;
    *)
        echo "Usage: $0 <interface> {apply|reset} [delay=DELAY] [jitter=JITTER] [loss=LOSS] [rate=RATE] [corrupt=CORRUPT] [duplicate=DUPLICATE] [reorder=REORDER]"
        exit 1
        ;;
esac