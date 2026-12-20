pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
Singleton {
    id: root
    property list<real> points: []
    readonly property real normalizationCeiling: 100
    property bool audioSignalActive: false
    readonly property bool cfgStereo: false
    property var subscriptions: ({})
    property int nextId: 1
    readonly property int bars: Math.max(32, ...Object.values(subscriptions))
    readonly property bool active: Object.keys(subscriptions).length > 0 && Mpris.players.values.some(p => p.isPlaying)
    function subscribe(count): int { var id=nextId++; updateSubscription(id,count); return id; }
    function updateSubscription(id,count): void { var next=Object.assign({},subscriptions); next[id]=Math.max(1,Math.min(256,Number(count)||32)); subscriptions=next; }
    function unsubscribe(id): void { var next=Object.assign({},subscriptions); delete next[id]; subscriptions=next; }
    Process {
        running:root.active
        command:["/usr/local/bin/python3.12","/usr/local/etc/xdg/quickshell/quantum/modules/materium/spectrum.py"]
        stdout:SplitParser {
            onRead:data=>{
                try {
                    const values=JSON.parse(data);
                    if(values.length!==32)return;
                    root.points=Array.from({length:root.bars},(_,i)=>100*values[Math.min(31,Math.floor(i*32/root.bars))]);
                    root.audioSignalActive=values.some(v=>v>.02);
                } catch (_) {}
            }
        }
        onExited:{root.points=[]; root.audioSignalActive=false}
    }
}
