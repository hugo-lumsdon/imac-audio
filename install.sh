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
acp=/usr/share/alsa-card-profile/mixer/profile-sets/imac162.conf
udevadm verify "${rule##*/}"
wpctl status >/dev/null
# Upgrade only known versions. Leave local edits alone.
internal=aebc3a7754ce2a2dd2f12fedc304e0820e4e63e13cc8c8122eb72ea47bdf4910
rc1=33fa365d66d875455fe2bef42856056198c7dcd9850ecb793c4df7a57d394c9f
previous=e90299feb5e086e945abb78eb034142f69ab36842788726571b03660e5bf77f8
previous_acp=ef491106fe01f2f3269feba7e7f62de0272d89c9d0e360fc1a83bbbb91240e3f
changed=no
for f in "$rule" "$conf" "$acp"; do
    cmp -s "${f##*/}" "$f" && continue
    if [[ -e $f ]]; then
        hash=$(sha256sum "$f")
        [[ ( $f == "$conf" && ( $hash == "$rc1  $f" || $hash == "$internal  $f" || $hash == "$previous  $f" ) ) ||
           ( $f == "$acp" && $hash == "$previous_acp  $f" ) ]] || die "Local changes in $f. Stopping."
    fi
    changed=yes
done
lookup() {
    wpctl status -n | awk -v name="$1" '{for(i=2;i<=NF;i++) if($i==name && $(i-1)~/^[0-9]+[.]$/) print int($(i-1))}'
}
raw=alsa_output.imac162.analog-surround-40
mic=alsa_input.imac162.analog-stereo
digital=alsa_output.imac162.iec958-stereo
reload_audio() {
    sudo udevadm control --reload
    sudo udevadm trigger --settle --action=change --subsystem-match=sound --sysname-match="$card"
    systemctl --user restart wireplumber
}
rollback() {
    trap - EXIT
    echo "Installation failed. Restoring previous configuration." >&2
    for f in "$conf" "$acp" "$rule"; do
        if [[ -f $backup/${f##*/} ]]; then
            sudo install -D -m644 "$backup/${f##*/}" "$f"
        else
            sudo rm -f -- "$f"
        fi
    done
    reload_audio
    rm -rf -- "$backup"
    exit 1
}
if [[ $changed == yes ]]; then
    if [[ ${1:-} == --check ]]; then echo "Matched $card. Installation or upgrade needed."; exit 1; fi
    old_mic=$(lookup "$mic")
    old_level=
    if [[ $old_mic ]]; then old_level=$(wpctl get-volume "$old_mic"); fi
    sudo -v
    backup=$(mktemp -d)
    for f in "$rule" "$conf" "$acp"; do
        if [[ -f $f ]]; then cp -- "$f" "$backup/"; fi
    done
    trap rollback EXIT
    for f in "$acp" "$rule" "$conf"; do
        sudo install -D -m644 "${f##*/}" "$f"
    done
    reload_audio
fi

ready() {
    speaker=$(lookup "$raw")
    stereo=$(lookup imac.stereo)
    device=$(lookup alsa_card.imac162)
    [[ $speaker =~ ^[0-9]+$ && $stereo =~ ^[0-9]+$ && $device =~ ^[0-9]+$ ]] || return 1
    [[ $(lookup "$digital") && $(lookup "$mic") ]] || return 1
    pw-cli enum-params "$device" Profile | grep -F 'String "imac162-speakers"' >/dev/null || return 1
    wpctl inspect "$speaker" | grep -F 'media.class = "Audio/Sink/Internal"' >/dev/null || return 1
    wpctl inspect "$stereo" | grep -F 'media.class = "Audio/Sink"' >/dev/null || return 1
    wpctl inspect "$(lookup imac.four)" | grep -F 'Stream/Output/Audio/Internal' >/dev/null || return 1
    local links ch
    links=$(pw-link -l) || return 1
    for ch in FL FR RL RR; do
        grep -A1 "^imac.four:output_$ch$" <<<"$links" | grep -F "$raw:playback_$ch" >/dev/null || return 1
    done
}
for attempt in {1..24}; do
    if ready; then break; fi
    sleep .5
done
ready || die "Combined profile or speaker links missing. Check the selected card profile."
echo "Combined speaker and digital profile active. Four crossover links verified."
if [[ ${1:-} != --check ]]; then
    if [[ ${old_level:-} == *MUTED* ]]; then
        wpctl set-mute "$(lookup "$mic")" 1
        [[ $(wpctl get-volume "$(lookup "$mic")") == *MUTED* ]] || die "Microphone mute could not be restored"
    fi
    wpctl set-volume "$speaker" 75%
    wpctl set-default "$stereo"
    if [[ $changed == yes ]]; then
        trap - EXIT
        rm -rf -- "$backup"
    fi
fi
echo "Underlying speakers"
wpctl get-volume "$speaker"
