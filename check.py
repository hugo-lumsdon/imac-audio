"""Generate quiet test tones, left then right, low then high on each side."""
import math, struct, wave, sys
with wave.open(sys.argv[1], 'wb') as wav:
    wav.setparams((2, 2, 48000, 0, 'NONE', ''))
    for side in range(2):
        for freq in (250, 5500):
            for i in range(24000):
                value = int((12000 if freq == 250 else 15500) * min(1, i/500, (24000-i)/500) *
                            math.sin(math.tau*freq*i/48000))
                wav.writeframesraw(struct.pack('<hh', value*(1-side), value*side))
