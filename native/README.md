# iMac16,2 speaker configuration experiment

For discussion on [PipeWire #4946](https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/4946). Only the two configuration files here are used. No compiled plug-in or custom session service is needed. The rest of the repository contains the separate v0.6 implementation.

**Experimental. Do not combine with the imac-audio package.** The installed package defines the same sink. The native variant has only been tested with simulated device events and audio on Debian 13. Keep the packaged version for normal use.

* The udev rule matches DMI product iMac16,2 and HDA codec 10134208 with subsystem 106b8100. It proposes an ACP name so the device rule can select software mixing before ACP opens the card.
* WirePlumber prefers the four-channel output with stereo input. A stored profile can take precedence. Its software DSP hook creates a stereo sink only when the matching four-channel node appears. The raw sink remains visible.
* PipeWire splits each side at 3.5 kHz after two high-pass sections near 112 Hz. PCM slots carry left high, left low, right high, right low. Fixed gains and independent hard clamps replace the linked dynamic limiter. Loud peaks may distort. This is not calibrated speaker protection.

## Validation

On PipeWire 1.4.2 and WirePlumber 0.5.8 an isolated policy session with a four-channel null sink passed left/right tone routing, rejection of a different subsystem ID, removal and recreation. The test enabled the DSP hook in the policy profile instead of main. With hide-parent enabled the isolated server aborted during a device lifecycle test. Leave it disabled.

The udev file passed udevadm verify. Actual cold boot naming, saved volume and profile behaviour, headphone insertion, and physical speaker response still need testing. The preference cannot force a switch back from an explicitly saved stereo profile. A model-specific ACP or UCM profile may be preferable.

For a clean test system, use /etc/udev/rules.d/91-imac162.rules and /etc/wireplumber/wireplumber.conf.d/85-imac-dsp.conf, then reboot. Check the card name and four links with wpctl status and pw-link -l. Start at low volume. To revert, remove those two files and reboot.
