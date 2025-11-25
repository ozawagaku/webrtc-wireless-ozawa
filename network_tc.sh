#!/bin/bash

IFACE=$1
ACTION=$2

if [[ -z $IFACE ]]; then
    echo "Error: Interface name is not specified."
    echo "Usage: $0 <interface> {apply|reset} [delay=DELAY] [loss=LOSS] [rate=RATE] [corrupt=CORRUPT] [duplicate=DUPLICATE] [reorder=REORDER]"
    exit 1
fi

DELAY="0ms"
LOSS="0%"
RATE=""
CORRUPT="0%"
DUPLICATE="0%"
REORDER="0%"

for ARG in "${@:3}"; do
    case $ARG in
        delay=*) DELAY="${ARG#*=}" ;;
        loss=*) LOSS="${ARG#*=}" ;;
        rate=*) RATE="${ARG#*=}" ;;
        corrupt=*) CORRUPT="${ARG#*=}" ;;
        duplicate=*) DUPLICATE="${ARG#*=}" ;;
        reorder=*) REORDER="${ARG#*=}" ;;
    esac
done

apply_tc() {
    echo "Applying network settings... Interface: $IFACE"
    # Delete existing qdisc
    tc qdisc del dev $IFACE root 2> /dev/null

    # Add root htb qdisc
    tc qdisc add dev $IFACE root handle 1: htb default 12

    # Add class (bandwidth limitation)
    if [[ -n $RATE ]]; then
        tc class add dev $IFACE parent 1: classid 1:1 htb rate $RATE ceil $RATE
    else
        tc class add dev $IFACE parent 1: classid 1:1 htb rate 1000mbit ceil 1000mbit
    fi

    # Apply netem to class
    tc qdisc add dev $IFACE parent 1:1 handle 10: netem delay $DELAY loss $LOSS corrupt $CORRUPT duplicate $DUPLICATE reorder $REORDER

    echo "Applied settings: delay=$DELAY, loss=$LOSS, rate=${RATE:-"unlimited"}, corrupt=$CORRUPT, duplicate=$DUPLICATE, reorder=$REORDER, interface=$IFACE"
}

reset_tc() {
    echo "Resetting network settings... Interface: $IFACE"
    tc qdisc del dev $IFACE root
    echo "Network settings for $IFACE have been reset"
}

case $ACTION in
    apply) apply_tc ;;
    reset) reset_tc ;;
    *)
        echo "Usage: $0 <interface> {apply|reset} [delay=DELAY] [loss=LOSS] [rate=RATE] [corrupt=CORRUPT] [duplicate=DUPLICATE] [reorder=REORDER]"
        exit 1
        ;;
esac
