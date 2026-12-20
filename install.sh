#!/bin/bash
set -euo pipefail
export LC_ALL=C
cd -- "$(dirname -- "$0")/native"
die() { echo "$*" >&2; exit 1; }
[[ $EUID != 0 ]] || die "Run as your desktop user. The installer requests sudo when needed."
[[ $# == 0 || ( $# == 1 && $1 == --check ) ]] || die "Usage: bash install.sh [--check]"
[[ $(cat /sys/class/dmi/id/product_name) == iMac16,2 ]] || die "Expected iMac16,2"
card=
for hw in /sys/class/sound/card*/hwC*D0; do
    [[ -r $hw/vendor_id && -r $hw/subsystem_id ]] || continue
    if [[ $(<"$hw/vendor_id") == 0x10134208 && $(<"$hw/subsystem_id") == 0x106b8100 ]]; then
        card=$(basename "$(dirname "$hw")")
    fi
done
[[ $card ]] || die "Matching CS4208 not found"
[[ ! -e /etc/pipewire/pipewire.conf.d/85-imac-stereo.conf ]] || die "Purge the old imac-audio package first"
rule=/etc/udev/rules.d/91-imac162.rules
conf=/etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf
udevadm verify "${rule##*/}"
wpctl status >/dev/null
# Allow an upgrade from the unmodified RC1 file only.
rc1=33fa365d66d875455fe2bef42856056198c7dcd9850ecb793c4df7a57d394c9f
changed=no
for f in "$rule" "$conf"; do
    cmp -s "${f##*/}" "$f" && continue
    if [[ -e $f ]]; then
        [[ $f == "$conf" && $(sha256sum "$f") == "$rc1  $f" ]] || die "Local changes in $f. Stopping."
    fi
    changed=yes
done
if [[ $changed == yes ]]; then
    if [[ ${1:-} == --check ]]; then echo "Matched $card. Installation or upgrade needed."; exit 0; fi
    sudo install -D -m644 "${rule##*/}" "$rule"
    sudo install -D -m644 "${conf##*/}" "$conf"
    sudo udevadm control --reload
    sudo udevadm trigger --settle --action=change --subsystem-match=sound --sysname-match="$card"
    systemctl --user restart wireplumber
fi

lookup() {
    wpctl status -n | awk -v name="$1" '{for(i=2;i<=NF;i++) if($i==name && $(i-1)~/^[0-9]+[.]$/) print int($(i-1))}'
}
raw=alsa_output.imac162.analog-surround-40
for attempt in {1..20}; do
    speaker=$(lookup "$raw")
    stereo=$(lookup imac.stereo)
    [[ $speaker && $stereo ]] && break
    sleep .5
done
[[ $speaker =~ ^[0-9]+$ && $stereo =~ ^[0-9]+$ ]] || die "Check the Analog Surround 4.0 profile. Volume unchanged."
device=$(lookup alsa_card.imac162)
[[ $device =~ ^[0-9]+$ ]] || die "Card missing"
pw-cli enum-params "$device" Route | grep -F 'String "analog-output-speaker"' >/dev/null || die "Speaker route inactive"
wpctl inspect @DEFAULT_AUDIO_SINK@ | grep -F 'node.name = "imac.stereo"' >/dev/null || die "Select iMac Speakers (Stereo) and rerun"
wpctl inspect "$(lookup imac.four)" | grep -F 'Stream/Output/Audio/Internal' >/dev/null || die "Internal crossover missing"
links=$(pw-link -l)
for ch in FL FR RL RR; do
    grep -A1 "^imac.four:output_$ch$" <<<"$links" | grep -F "$raw:playback_$ch" || die "Missing $ch link"
done
if [[ ${1:-} != --check ]]; then
    wpctl set-volume "$speaker" 75%
fi
echo "Underlying speakers"
wpctl get-volume "$speaker"
