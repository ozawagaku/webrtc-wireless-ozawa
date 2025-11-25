#!/bin/bash

IFACE=$1
ACTION=$2

if [[ -z $IFACE ]]; then
    echo "エラー: インターフェース名が指定されていません。"
    echo "使用方法: $0 <インターフェース名> {apply|reset} [delay=遅延] [loss=パケットロス] [rate=帯域幅] [corrupt=破損率] [duplicate=複製率] [reorder=入れ替え率]"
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
    echo "ネットワーク設定を適用中... インターフェース: $IFACE"
    # 既存のqdiscを削除
    tc qdisc del dev $IFACE root 2> /dev/null

    # ルートにhtbを設定
    tc qdisc add dev $IFACE root handle 1: htb default 12

    # クラスを追加（帯域制限）
    if [[ -n $RATE ]]; then
        tc class add dev $IFACE parent 1: classid 1:1 htb rate $RATE ceil $RATE
    else
        tc class add dev $IFACE parent 1: classid 1:1 htb rate 1000mbit ceil 1000mbit
    fi

    # netemをクラスに適用
    tc qdisc add dev $IFACE parent 1:1 handle 10: netem delay $DELAY loss $LOSS corrupt $CORRUPT duplicate $DUPLICATE reorder $REORDER

    echo "適用しました: 遅延=$DELAY, パケットロス=$LOSS, 帯域=${RATE:-"制限なし"}, 破損=$CORRUPT, 複製=$DUPLICATE, 入れ替え=$REORDER, 対象インターフェース=$IFACE"
}

reset_tc() {
    echo "ネットワーク設定をリセット中... インターフェース: $IFACE"
    tc qdisc del dev $IFACE root
    echo "$IFACE のネットワーク設定をリセットしました"
}

case $ACTION in
    apply) apply_tc ;;
    reset) reset_tc ;;
    *) 
        echo "使用方法: $0 <インターフェース名> {apply|reset} [delay=遅延] [loss=パケットロス] [rate=帯域幅] [corrupt=破損率] [duplicate=複製率] [reorder=入れ替え率]"
        exit 1
        ;;
esac