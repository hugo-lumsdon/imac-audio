#!/bin/bash
# Exercise the private 0.5.13 installation with a synthetic four-channel device.
set -euo pipefail
cd "$(dirname "$0")"
base=$(realpath "${1:?Pass the WirePlumber 0.5.13 install prefix}")
[[ -x $base/bin/wireplumber ]]
tmp=$(mktemp -d)
cleanup() {
    if [[ ${pulse:-} ]]; then kill "$pulse" 2>/dev/null || true; wait "$pulse" || true; fi
    if [[ ${wp:-} ]]; then kill "$wp" 2>/dev/null || true; wait "$wp" || true; fi
    if [[ ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    if [[ -f $tmp/session ]]; then tail -5 "$tmp/session"; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
unset PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR PIPEWIRE_CONFIG_DIR WIREPLUMBER_CONFIG_DIR
export XDG_RUNTIME_DIR=$tmp XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data
d=$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d
mkdir -p "$d" "$XDG_DATA_HOME/wireplumber/scripts"
export LD_LIBRARY_PATH="$base/lib" PATH="$base/bin:$PATH"
export WIREPLUMBER_CONFIG_DIR="$XDG_CONFIG_HOME/wireplumber:$base/share/wireplumber"
export WIREPLUMBER_DATA_DIR="$base/share/wireplumber" WIREPLUMBER_MODULE_DIR="$base/lib/wireplumber-0.5"
wireplumber --version | tee "$tmp/version"
grep -Fq "Linked with libwireplumber 0.5.13" "$tmp/version"
bash internal-graph.sh > "$d/85-imac.conf"
mkdir -p "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d"
cp stereo-loopback.conf "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d/85-imac.conf"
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
sleep .5
wireplumber -p policy >"$tmp/session" 2>&1 &
wp=$!
sleep .7
sink=alsa_output.imac162.analog-surround-40
pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=alsa_output.imac162.analog-surround-40 alsa.components="HDA:10134208,106b8100,00100300" media.class=Audio/Sink/Internal object.linger=true audio.position=[ FL FR RL RR ] }'
sleep .7
id=$(pw-dump | python3 -c 'import json,sys
nodes={o["info"]["props"].get("node.name"):o["id"] for o in json.load(sys.stdin) if o["type"].endswith(":Node")}
assert {"imac.stereo","imac.four"}.issubset(nodes)
print(nodes[sys.argv[1]])' "$sink")
pw-cli set-param "$id" Props "{ params: [ \"debug.wav-path\" \"$tmp/sink.wav\" ] }" >/dev/null
pipewire-pulse >"$tmp/pulse.log" 2>&1 &
pulse=$!
export PULSE_SERVER="unix:$tmp/pulse/native"
sleep .5
/usr/bin/python3 check-mixer.py
wpctl inspect @DEFAULT_AUDIO_SINK@ | grep -F 'node.name = "imac.stereo"'
pw-play "$tmp/test.wav"
/usr/bin/python3 check-mixer.py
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
