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
    echo "Usage: $0 <interface> {apply|reset} [delay=DELAY] [loss=LOSS] [rate=RATE] [corrupt=CORRUPT] [duplicate=DUPLICATE] [reorder=REORDER]"
    exit 1
fi

# デフォルト値
DELAY="0ms"
LOSS="0%"
RATE=""
CORRUPT="0%"
DUPLICATE="0%"
REORDER="0%"

# 引数解析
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
    
    # 既存設定の削除（エラーが出ても無視して続行）
    tc qdisc del dev "$IFACE" root 2> /dev/null

    # エラーで止まるように設定（以降のコマンドが失敗したらスクリプトを終了）
    set -e

    # --- 修正点: default 1 に変更 (classid 1:1 に合わせる) ---
    # ルートqdiscの追加
    tc qdisc add dev "$IFACE" root handle 1: htb default 1

    # クラス(帯域制限)の追加
    # RATEが空なら論理上の上限(100Gbpsなど)を設定して実質制限なしにするか、
    # RATE指定がない場合は帯域制限なしでNetemだけかける構成にするのが一般的ですが、
    # ここでは元のロジックに従いデフォルト値を設定します。
    if [[ -n "$RATE" ]]; then
        tc class add dev "$IFACE" parent 1: classid 1:1 htb rate "$RATE" ceil "$RATE"
    else
        # 1000mbit (1Gbps) をデフォルトとする
        tc class add dev "$IFACE" parent 1: classid 1:1 htb rate 1000mbit ceil 1000mbit
    fi

    # Netem(遅延・ロス等)をクラスに適用
    tc qdisc add dev "$IFACE" parent 1:1 handle 10: netem \
        delay "$DELAY" \
        loss "$LOSS" \
        corrupt "$CORRUPT" \
        duplicate "$DUPLICATE" \
        reorder "$REORDER"

    # 設定解除
    set +e

    echo "Successfully applied settings:"
    echo "  Interface: $IFACE"
    echo "  Delay: $DELAY"
    echo "  Loss: $LOSS"
    echo "  Rate: ${RATE:-"1000mbit (default)"}"
    echo "  Corrupt: $CORRUPT"
    echo "  Duplicate: $DUPLICATE"
    echo "  Reorder: $REORDER"
}

reset_tc() {
    echo "Resetting network settings... Interface: $IFACE"
    if tc qdisc del dev "$IFACE" root 2> /dev/null; then
        echo "Network settings for $IFACE have been reset."
    else
        echo "No active configuration found or failed to reset (Interface might be down or incorrect)."
    fi
}

case "$ACTION" in
    apply) apply_tc ;;
    reset) reset_tc ;;
    *)
        echo "Usage: $0 <interface> {apply|reset} [delay=DELAY] [loss=LOSS] [rate=RATE] [corrupt=CORRUPT] [duplicate=DUPLICATE] [reorder=REORDER]"
        exit 1
        ;;
esac