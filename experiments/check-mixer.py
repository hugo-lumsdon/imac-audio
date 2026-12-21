"""Check the private PulseAudio server through Cinnamon's mixer library."""
import gi
gi.require_version("Cvc", "1.0")
from gi.repository import Cvc, GLib

control = Cvc.MixerControl(name="iMac stereo test")
control.open()
loop = GLib.MainLoop()
GLib.timeout_add(800, loop.quit)
loop.run()
sinks = {s.props.name: s for s in control.get_sinks()}
assert set(sinks) == {"imac.stereo"}, list(sinks)
channels = sinks["imac.stereo"].get_channel_map()
result = channels.get_num_channels(), channels.can_balance(), channels.can_fade()
print("Cinnamon channels, balance, fade", result)
assert result == (2, True, False)
