# Bash helpers for install.sh and the private test server.
lookup() {
    wpctl status -n | awk -v name="$1" '{for(i=2;i<=NF;i++) if($i==name && $(i-1)~/^[0-9]+[.]$/) print int($(i-1))}'
}

filter_pair() {
    local group output
    output=$(lookup imac.four) || return 1
    [[ $1 =~ ^[0-9]+$ && $output =~ ^[0-9]+$ ]] || return 1
    group=$(wpctl inspect "$1" | sed -n 's/.*node.group = "\(filter-chain-[^"]*\)".*/\1/p') || return 1
    [[ -n $group ]] || return 1
    wpctl inspect "$output" | grep -F "node.group = \"$group\"" >/dev/null
}

speaker_links() {
    local links ch
    links=$(pw-link -l) || return 1
    for ch in FL FR RL RR; do
        grep -A1 "^imac.four:output_$ch$" <<<"$links" | grep -F "$1:playback_$ch" >/dev/null || return 1
    done
}

# Suspended nodes can acknowledge volume writes without applying them.
# Feed only silence through the verified stereo sink, then read both levels back.
set_levels() {
    local stereo_id=$1 raw_id=$2 master=$3 gain=$4 worker
    head -c 384000 /dev/zero | timeout 6 pw-play --raw --format s16 --rate 48000 \
        --channels 2 --target imac.stereo - &
    worker=$!
    sleep .6
    wpctl set-volume "$stereo_id" "$master" && wpctl set-volume "$raw_id" "$gain" || {
        wait "$worker" || true
        return 1
    }
    wait "$worker" || return 1
    [[ $(wpctl get-volume "$stereo_id") == "Volume: $master"* &&
       $(wpctl get-volume "$raw_id") == "Volume: $gain"* ]]
}
