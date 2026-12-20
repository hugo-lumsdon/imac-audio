#!/usr/bin/python3
"""Blind one-slot listening test for iMac16,2. No microphone access."""
import math, random, struct, subprocess, tempfile, wave, sys
from pathlib import Path

RAW = "alsa_output.pci-0000_00_1b.0.analog-surround-40"
LABELS = ("left tweeter", "left woofer", "right tweeter", "right woofer")

def write_trial(path, slot):
    # Limit low-frequency exposure on unknown tweeters. Each trial contains identical samples.
    with wave.open(str(path), "wb") as wav:
        wav.setparams((4, 2, 48000, 0, "NONE", ""))
        for freq in (400, 900, 3200):
            frames = bytearray(48000 * 8)
            for i in range(18000 if freq == 400 else 36000):
                envelope = min(1, i/2000, ((18000 if freq == 400 else 36000)-i)/2000)
                value = round(750 * envelope * math.sin(math.tau*i*freq/48000))
                struct.pack_into("<h", frames, i*8+2*slot, value)
            wav.writeframesraw(frames)

def play(slot):
    with tempfile.TemporaryDirectory() as d:
        path = Path(d)/"trial.wav"
        write_trial(path, slot)
        subprocess.run(["pw-play","--target",RAW,"--channel-map","FL,FR,RL,RR",
                        "-P","{ stream.dont-remix = true node.dont-fallback = true }",
                        str(path)], check=True)

if __name__ == "__main__":
    if Path("/sys/class/dmi/id/product_name").read_text().strip() != "iMac16,2":
        sys.exit("Expected iMac16,2")
    order = list(range(4))
    random.shuffle(order)
    print("Unplug headphones, pause music and sit centred. This bypasses the stereo slider.")
    print("Each trial plays 400, 900 and 3200 Hz on one slot. Compare the SAME pitch across trials.")
    notes = []
    for i, slot in enumerate(order, 1):
        input(f"Press Enter for trial {i}. ")
        while True:
            play(slot)
            note = input("Side and relative strength of each pitch, or r to replay > ")
            if note.lower() != "r":
                notes.append(note)
                break
    print("Trial | Slot | Published assignment | Your observation")
    for i, slot in enumerate(order):
        print(i+1, slot, LABELS[slot], notes[i], sep=" | ")
