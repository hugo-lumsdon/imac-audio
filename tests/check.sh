#!/bin/bash
# Test the stock Debian audio stack with a synthetic four-channel device.
set -euo pipefail
cd "$(dirname "$0")"

tmp=$(mktemp -d)
cleanup() {
    if [[ ${pulse:-} ]]; then kill "$pulse" 2>/dev/null || true; wait "$pulse" || true; fi
    if [[ ${wp:-} ]]; then kill "$wp" 2>/dev/null || true; wait "$wp" || true; fi
    if [[ ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi

    rm -rf -- "$tmp"
}
trap cleanup EXIT
unset PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR PIPEWIRE_CONFIG_DIR WIREPLUMBER_CONFIG_DIR
export XDG_RUNTIME_DIR=$tmp XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data
export PIPEWIRE_CONFIG_DIR=/usr/share/pipewire
d=$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d
mkdir -p "$d" "$XDG_DATA_HOME/wireplumber/scripts"
export WIREPLUMBER_CONFIG_DIR="$XDG_CONFIG_HOME/wireplumber:/usr/share/wireplumber"
wireplumber --version
sed "s/main =/policy =/" ../native/85-imac-dsp.conf > "$d/85-imac.conf"
cat >"$d/90-test.conf" <<'END'
wireplumber.components = [
 { name = mock.lua type = script/lua provides = test.mock }
]
wireplumber.profiles = { policy = { test.mock = required } }
END
cat >"$XDG_DATA_HOME/wireplumber/scripts/mock.lua" <<'END'
local rules = Conf.get_section_as_json ("monitor.alsa.rules", Json.Array {})
local function props(node,codec)
  return JsonUtils.match_rules_update_properties(rules, {
    ["factory.name"]="support.null-audio-sink",
    ["node.name"]=node,
    ["alsa.components"]=codec,
    ["media.class"]="Audio/Sink",
    ["audio.position"]="[ FL FR RL RR ]"
  })
end
local name="alsa_output.imac162.analog-surround-40"
local codec="HDA:10134208,106b8100,00100300"
local key="media.class"
assert("Audio/Sink"==props("alsa_output.imac162.analog-stereo",codec)[key])
assert("Audio/Sink"==props("alsa_output.imac162.iec958-stereo",codec)[key])
assert("Audio/Sink"==props("alsa_output.other.analog-surround-40",codec)[key])
local p=props(name,codec)
assert(p[key]=="Audio/Sink/Internal")
test_node=Node("adapter",p)
test_node:activate(Feature.Proxy.BOUND)
END
python3 - "$tmp/test.wav" <<'PY'
import math, struct, sys, wave
with wave.open(sys.argv[1], 'wb') as f:
    f.setparams((2,2,48000,0,'NONE',''))
    for side in range(2):
        for hz in (250,5500):
            for i in range(24000):
                x=int(12000*math.sin(math.tau*hz*i/48000))
                f.writeframesraw(struct.pack('<hh',x*(1-side),x*side))
PY
pipewire >"$tmp/server" 2>&1 &
pid=$!
for i in {1..50}; do [[ -S $tmp/pipewire-0 ]] && break; sleep .1; done
[[ -S $tmp/pipewire-0 ]]
sleep .5
wireplumber -p policy >"$tmp/session" 2>&1 &
wp=$!
sleep .7
sink=alsa_output.imac162.analog-surround-40
sleep .7
id=$(pw-dump | python3 -c 'import json,sys
nodes={o["info"]["props"].get("node.name"):o["id"] for o in json.load(sys.stdin) if o["type"].endswith(":Node")}
assert "imac.stereo" in nodes and "imac.four" in nodes
print(nodes[sys.argv[1]])' "$sink")
source ../audio.sh
filter_pair "$(lookup imac.stereo)"
speaker_links "$sink"
wpctl status -n | grep imac
wpctl inspect @DEFAULT_AUDIO_SINK@ | grep -F 'node.name = "imac.stereo"'
set_levels "$(lookup imac.stereo)" "$id" 0.55 0.75
echo "Verified master 55% and internal gain 75%"
set_levels "$(lookup imac.stereo)" "$id" 1.00 1.00
pw-link -l | grep -A1 '^imac.four:output'
pipewire-pulse >"$tmp/pulse.log" 2>&1 &
pulse=$!
sleep .5
PULSE_SERVER="unix:$tmp/pulse/native" /usr/bin/python3 mixer.py
kill "$pulse"; wait "$pulse" || true; unset pulse
pw-cli set-param "$id" Props "{ params: [ \"debug.wav-path\" \"$tmp/sink.wav\" ] }" >/dev/null
pw-play --target imac.stereo "$tmp/test.wav"
sleep .4
kill "$wp"; wait "$wp" || true; unset wp
kill "$pid"; wait "$pid" || true; unset pid
python3 - "$tmp/sink.wav" <<'PY'
import array, pathlib, struct, sys
data = pathlib.Path(sys.argv[1]).read_bytes()
assert struct.unpack_from('<HHI',data,20)==(3,4,48000)
samples = array.array('f',data[data.index(b'data')+8:])
start = next(i//4 for i,x in enumerate(samples) if abs(x)>.001)
for n,slot in enumerate((1,0,3,2)):
    pos = (start+n*24000+8000)*4
    peaks = [max(map(abs,samples[pos+c:pos+32000:4])) for c in range(4)]
    assert .04 < peaks[slot] < .25 and peaks[slot] > 2*peaks[slot^1], peaks
    assert max(peaks[slot^2], peaks[slot^3]) < .0001, peaks
    print(('Left low','Left high','Right low','Right high')[n], [round(x,5) for x in peaks])
PY
