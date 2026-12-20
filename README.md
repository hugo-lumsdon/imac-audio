# iMac16,2 stereo speakers for Linux

Experimental configuration for the Late 2015 iMac16,2 with CS4208 subsystem 106b8100. Uses WirePlumber and PipeWire built-ins. No custom binary or session service.

## Install system-wide on Debian 13

Remove the old imac-audio package first if installed (`sudo apt purge imac-audio`). From this directory, run

```sh
sudo install -D -m 644 native/91-imac162.rules /etc/udev/rules.d/91-imac162.rules
sudo install -D -m 644 native/85-imac-dsp.conf /etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf
sudo udevadm control --reload
sudo udevadm trigger --settle --action=change --subsystem-match=sound --sysname-match='card[0-9]*'
systemctl --user restart wireplumber
wpctl status
```

Use **iMac Speakers (Stereo)** at low volume. The raw Surround 4.0 output bypasses the crossover. If the filter is missing, check the card profile is Analog Surround 4.0 with Analog Stereo Input. Saved preferences can override automatic selection.

## Mixer levels

The crossover uses an internal playback stream so Cinnamon does not list it as an unnamed application. Use the stereo master for everyday listening.

### Set the speaker level during installation

Pause playback and lower the stereo master first. The following step sets the underlying Surround 4.0 speaker route to 75% for the current account, replacing its previous level. WirePlumber saves subsequent changes. Other accounts keep their own levels.

```sh
speaker=$(wpctl status -n | awk '$3 == "alsa_output.imac162.analog-surround-40" {print int($2)}')
if [ -n "$speaker" ] && wpctl inspect @DEFAULT_AUDIO_SINK@ | grep -Fq 'node.name = "imac.stereo"'; then
  wpctl set-volume "$speaker" 75%
else
  echo "Select iMac Speakers (Stereo) and check the Surround 4.0 profile first."
fi
```

On the test iMac the original 40% setting sounded quiet even with the stereo master at 100%. The 75% setting is a listening result, not a calibrated limit.

## Remove

```sh
sudo rm /etc/udev/rules.d/91-imac162.rules /etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf
sudo udevadm control --reload
sudo udevadm trigger --settle --action=change --subsystem-match=sound --sysname-match='card[0-9]*'
systemctl --user restart wireplumber
```

## Test scope

On one iMac16,2 running Debian 13, PipeWire 1.4.2 and WirePlumber 0.5.8, a live udev change and WirePlumber restart selected the stereo filter automatically. Five-second 250 Hz and 5.5 kHz tones on each side through the desktop default passed a listening check. All four links were present. The slot order is left high, left low, right high, right low.

The 3.5 kHz crossover, bass roll-off and individual hard clamps are experimental. Peaks may distort. Speaker protection has not been calibrated. Cold boot, other accounts, headphone switching and volume restoration remain unverified. The raw output remains visible because hiding it caused an abort in an isolated lifecycle test.

[PipeWire discussion](https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/4946)
