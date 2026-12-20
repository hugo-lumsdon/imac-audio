# iMac Audio

Stereo sound and working master volume for the **2015 iMac16,2** with the Cirrus CS4208. Tested on Debian 13 (amd64) with PipeWire 1.4 and WirePlumber 0.5.

The built-in speakers use four channels for two tweeters and two woofers. This plug-in splits stereo at 3.5 kHz, limits peaks and restores the four-channel route when you switch back to **iMac Speakers (Stereo)**.

## Install

[Download the Debian package](https://github.com/hugo-lumsdon/imac-audio/releases/download/v0.6.0/imac-audio_0.6.0_amd64.deb), then run these commands in the download folder. Restarting audio briefly interrupts playback.

```sh
sudo apt install ./imac-audio_0.6.0_amd64.deb
systemctl --user daemon-reload
systemctl --user restart pipewire pipewire-pulse wireplumber
```

Select **iMac Speakers (Stereo)** and start at low volume. The original Speakers output bypasses the plug-in. Automatic headphone switching is unsupported.

To remove it, run `sudo apt purge imac-audio` and reboot.

## Build

Install `build-essential` and `ladspa-sdk`, then run `./build-deb`. The package is written to the parent directory. Contributions welcome via pull request.

Thanks to [zerofox3d](https://github.com/zerofox3d/imac16-2-linux/tree/main/audio) for documenting the speaker wiring.
