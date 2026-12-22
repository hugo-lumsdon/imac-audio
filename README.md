# Stereo speakers for the 2015 iMac

For **iMac16,2** with Cirrus CS4208 subsystem `106b8100` on Debian 13. Applications see one stereo speaker output with balance and no rear fade. S/PDIF remains available.

WirePlumber sets up a PipeWire filter chain. PipeWire’s built-in filters split left and right at 3.5 kHz into four speaker feeds. No custom audio plug-in, kernel module or login script is required.

## Install

Download the source archive from [Releases](https://github.com/hugo-lumsdon/imac-audio/releases/latest) and extract it. If you installed the legacy v0.6 package, remove it first with `sudo apt purge imac-audio`. Undo any experimental loopback setup before installing.

Pause playback, turn the volume down and run these commands from the extracted folder as your desktop user.

```bash
bash install.sh
bash install.sh --check
```

The installer requests sudo for three system-wide configuration files and reloads audio when needed. It selects **iMac Speakers (Stereo)** and verifies 75% internal gain in your session. A new stereo output starts at 55%. Other users get the configuration at login and keep their own levels and device preferences.

The read-only check verifies the files, active profile, filter chain and four links. The speaker icon can vary by desktop. After using the headphone profile, select **iMac Speakers and Digital Output with Stereo Input** to return.

## Test coverage

Tested on one iMac with PipeWire 1.4.2 and WirePlumber 0.5.8. Low and high tones played on both sides. The stereo default, links and levels survived reboot. Second-account defaults and headphone switching still need testing. The speaker limits were tuned by ear. Start quietly.

Developers can run `bash tests/check.sh` with Debian’s PipeWire tools, WirePlumber, Python 3 and Cinnamon Cvc bindings. It uses an isolated server and records a simulated four-channel sink.

## Remove

Remove only the files installed by this project, then reboot.

```bash
sudo rm /etc/udev/rules.d/91-imac162.rules /etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf
sudo rm /usr/share/alsa-card-profile/mixer/profile-sets/imac162.conf
```

[PipeWire discussion](https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/4946) · [WirePlumber discussion](https://gitlab.freedesktop.org/pipewire/wireplumber/-/work_items/1083)
