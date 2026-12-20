"""Simulate device selection without touching the desktop."""
from unittest.mock import patch
from tempfile import TemporaryDirectory
import os
import activate as a

def node(i,name,vol):
    return dict(id=i,info=dict(props={'node.name':name},
        params={'Props':[{'channelVolumes':[vol**3]}]}))

def test():
    params={'EnumProfile':[dict(index=7,name=a.PROFILE)],'Profile':[dict(index=1)]}
    card=dict(id=1,info=dict(props={'device.name':a.CARD},params=params))
    value={'name':'imac.stereo'}
    meta=dict(props={'metadata.name':'default'},
              metadata=[dict(key='default.configured.audio.sink',value=value)])
    graph=[meta,card,node(2,'imac.stereo',.88),node(3,'imac.four',.38)]
    changes=[]
    def change(*args):
        changes.append(args)
        if args[0]=='set-profile':
            params['Profile']=[dict(index=7)]
            graph.append(node(4,a.OUTPUT+'analog-surround-40',.70))
    with TemporaryDirectory() as tmp, patch.dict(os.environ, XDG_STATE_HOME=tmp), \
         patch.object(a,'graph',return_value=graph), patch.object(a,'control',change), \
         patch.object(a.time,'sleep'):
        for name in ['bluez_output.test','alsa_output.usb-test','alsa_output.hdmi-test']:
            value['name']=name
            a.repair(startup=True)
            a.repair()
        value['name']=a.OUTPUT+'analog-stereo'
        a.repair()
        assert changes==[]
        value['name']='imac.stereo'
        params['EnumRoute']=[dict(name='analog-output-headphones',available='yes')]
        a.repair()
        assert changes==[]
        params['EnumRoute']=[]
        a.repair()
        assert changes==[('set-profile',1,7),('set-volume',2,'0.334400'),('set-volume',3,'100%')],changes
        graph[2]=node(2,'imac.stereo',.3344)
        graph[3]=node(3,'imac.four',1)
        changes.clear()
        a.repair()
        assert not changes
    print("Routing and gain checks passed")
test()
