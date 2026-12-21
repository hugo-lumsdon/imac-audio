# Stereo speakers for iMac16,2

For the Late 2015 iMac16,2 with Cirrus CS4208 subsystem `106b8100`. PipeWire splits left and right into separate woofer and tweeter feeds. Cinnamon shows one stereo speaker output with balance and no active front/rear fade. S/PDIF stays available.

## Install on Debian 13

If you installed the [older package](https://github.com/hugo-lumsdon/imac-audio/releases/tag/v0.6.0), remove it first with `sudo apt purge imac-audio`. Pause playback, lower the volume and run from the project directory as your desktop user.

```bash
bash install.sh
```

The installer uses sudo to install three configuration files system-wide and restarts WirePlumber for the current user. Other users pick up the configuration at login. No per-user installer or background script is needed.

Use **iMac Speakers (Stereo)** for volume. The installer selects it and sets the hidden four-channel output to 75% for the current user. Other accounts can have different levels, defaults and saved profiles. Start at low volume. The crossover and limits were tuned by ear on one machine.

Headphones share the analog device. To switch back from the headphone profile, select **iMac Speakers and Digital Output with Stereo Input**.

Run `bash install.sh --check` to check the installed files, profile and four speaker connections without making changes.

## Remove

```sh
sudo rm /etc/udev/rules.d/91-imac162.rules /etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf
sudo rm /usr/share/alsa-card-profile/mixer/profile-sets/imac162.conf
sudo udevadm control --reload
sudo udevadm trigger --settle --action=change --subsystem-match=sound --sysname-match='card[0-9]*'
systemctl --user restart wireplumber
```

## Testing

Tested on Debian 13 with PipeWire 1.4.2 and WirePlumber 0.5.8. Low and high tones played on both sides. After a reboot, the stereo default, four speaker links and both volume levels were restored. A second account has not been tested.

[WirePlumber discussion](https://gitlab.freedesktop.org/pipewire/wireplumber/-/work_items/1083)
