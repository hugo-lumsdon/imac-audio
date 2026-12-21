#!/bin/bash
# Run only against a private null sink. Supply the stock 0.5.13 filter-graph.lua.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
cleanup() {
    if [[ ${wp:-} ]]; then kill "$wp" 2>/dev/null || true; wait "$wp" || true; fi
    if [[ ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
unset PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR PIPEWIRE_CONFIG_DIR WIREPLUMBER_CONFIG_DIR
export XDG_RUNTIME_DIR=$tmp XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data
d=$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d
mkdir -p "$d" "$XDG_DATA_HOME/wireplumber/scripts"
cp "${1:?Pass the absolute path to WirePlumber 0.5.13 src/scripts/node/filter-graph.lua}" "$XDG_DATA_HOME/wireplumber/scripts/filter-graph.lua"
cat >"$d/80-hook.conf" <<'HOOK'
wireplumber.components = [
 { name = filter-graph.lua type = script/lua provides = hooks.filter.graph }
]
wireplumber.profiles = { policy = { hooks.filter.graph = required } }
HOOK
bash experiments/internal-graph.sh >"$d/85-imac.conf"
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
pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=alsa_output.imac162.analog-surround-40 alsa.components="HDA:10134208,106b8100,00100300" media.class=Audio/Sink object.linger=true audio.position=[ FL FR RL RR ] }'
sleep .7
id=$(pw-dump | python3 -c 'import json,sys
nodes={o["info"]["props"].get("node.name"):o["id"] for o in json.load(sys.stdin) if o["type"].endswith(":Node")}
assert not {"imac.stereo","imac.four"}.intersection(nodes)
print(nodes[sys.argv[1]])' "$sink")
pw-cli set-param "$id" Props "{ params: [ \"debug.wav-path\" \"$tmp/sink.wav\" ] }" >/dev/null
pw-play --target "$sink" "$tmp/test.wav"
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
