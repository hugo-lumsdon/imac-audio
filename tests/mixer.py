import gi
gi.require_version('Cvc','1.0')
from gi.repository import Cvc, GLib
c=Cvc.MixerControl(name="Mixer inspection")
c.open()
loop=GLib.MainLoop()
GLib.timeout_add(500,loop.quit)
loop.run()
for s in c.get_sinks():
 m=s.get_channel_map()
 print(s.props.name,s.props.description,m.get_num_channels(),m.can_fade(),m.can_balance())
sinks = {s.props.name:s for s in c.get_sinks()}
assert 'alsa_output.imac162.analog-surround-40' not in sinks, "Raw output still visible"
m=sinks['imac.stereo'].get_channel_map()
assert m.get_num_channels()==2 and not m.can_fade() and m.can_balance()
