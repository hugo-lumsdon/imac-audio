# WirePlumber 0.5.13 stereo experiment

For the [reboot-tested Debian configuration](https://github.com/hugo-lumsdon/imac-audio/tree/main), use main. The installer on this branch does not install the experiment.

The internal crossover alone left Cinnamon showing four channels with Fade. A two-channel PipeWire loopback in front of the hidden four-channel sink gives Cinnamon one stereo output with balance and no Fade. WirePlumber applies the crossover inside the hardware sink.

Run the isolated test with a WirePlumber 0.5.13 installation prefix containing bin, lib and share, PipeWire 1.4.2, pipewire-pulse and Cinnamon’s Cvc Python bindings.

```sh
bash experiments/check-stereo.sh /absolute/path/to/wireplumber-0.5.13
```

The test uses a private server and a simulated four-channel sink. It checks the default output, Cinnamon channel map and recorded left/right woofer and tweeter signals. The loopback is unconditional in this test. Do not install it system-wide. Hardware detection, unplugging and physical playback still need testing with this variant.

# iMac16,2 stereo speakers for Linux

Experimental configuration for the Late 2015 iMac16,2 with CS4208 subsystem 106b8100. Uses WirePlumber and PipeWire built-ins. No custom binary or session service.

## Install system-wide on Debian 13

Remove the old package first if installed (`sudo apt purge imac-audio`). Pause playback and lower the master volume. From the extracted directory run as your desktop user

```bash
bash install.sh
```

The one-off Bash installer requests sudo to install three system-wide configuration files. It checks the speaker route and all four links, selects iMac Speakers as the default and sets the underlying speaker level to **75%** for the current account. It installs no scripts or services. Use `bash install.sh --check` for a read-only check.

Use **iMac Speakers (Stereo)** for everyday volume control. The raw Surround 4.0 output bypasses the crossover. The combined card profile keeps S/PDIF and the four-channel speaker output available together. Switching between these outputs no longer requires a card profile change.

Headphones use a separate profile because they share the analog device. Selecting that profile or turning the card off can still remove the speaker filter. To return, select **iMac Speakers and Digital Output with Stereo Input**, then **iMac Speakers (Stereo)**.

WirePlumber saves levels per account. Other accounts get the crossover automatically on the matching profile and retain their own levels. Running the installer again resets the current account’s underlying speaker level to 75%. This level was tested by ear on one iMac and is not a calibrated limit.

## Remove

```sh
sudo rm /etc/udev/rules.d/91-imac162.rules /etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf
sudo rm /usr/share/alsa-card-profile/mixer/profile-sets/imac162.conf
sudo udevadm control --reload
sudo udevadm trigger --settle --action=change --subsystem-match=sound --sysname-match='card[0-9]*'
systemctl --user restart wireplumber
```

## Test scope

On one iMac16,2 running Debian 13, PipeWire 1.4.2 and WirePlumber 0.5.8, a live udev change and WirePlumber restart selected the stereo filter automatically. Five-second 250 Hz and 5.5 kHz tones on each side through the desktop default passed a listening check. All four links were present. The slot order is left high, left low, right high, right low.

Switching the default output with `wpctl` from iMac Speakers to S/PDIF, raw Surround 4.0 and back preserved the same stereo node, all four links, microphone mute and the 75% speaker setting. This checks routing, not optical playback.

The 3.5 kHz crossover, bass roll-off and individual hard clamps are experimental. Peaks may distort. Speaker protection has not been calibrated. Cold boot, other accounts, headphone switching and volume restoration remain unverified. The raw output remains visible because hiding it caused an abort in an isolated lifecycle test.

[PipeWire discussion](https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/4946)

## Experimental internal crossover

[WirePlumber feedback](https://gitlab.freedesktop.org/pipewire/wireplumber/-/work_items/1083#note_3871270) confirmed the profile split and internal stream class. A saved desktop profile takes precedence over the preferred profile. WirePlumber 0.5.8 can miss profile selection on jack removal.

For WirePlumber 0.5.13, `bash experiments/internal-graph.sh` prints an alternative fragment using `node.filter-graph.rules`. It applies the same crossover inside the four-channel sink. The hardware node keeps its name and four ports. There is no separate stereo sink or independent gain stage. Never load both fragments together. The regular installer and its checks still target the separate stereo sink.

To reproduce the isolated test on Debian 13, run from the repository root with Python 3 and a trusted [WirePlumber 0.5.13 source checkout](https://gitlab.freedesktop.org/pipewire/wireplumber/-/tree/0.5.13).

```sh
bash experiments/check-internal.sh /absolute/path/to/wireplumber/src/scripts/node/filter-graph.lua
```

This loads the stock 0.5.13 hook in a private 0.5.8 policy session and checks four channels of a null sink with 250 Hz and 5.5 kHz stereo tones. It does not exercise a full 0.5.13 installation, physical volume, multichannel content or headphones. Keep this experiment off real speakers pending gain and routing checks. The installed 0.5.8 configuration leaves hide-parent disabled because enabling it reproduced a PipeWire 1.4.2 assertion during permission changes.
