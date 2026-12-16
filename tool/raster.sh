#!/bin/sh
# usage: tool/raster.sh <adb-serial> <vm-service-url>   (url as printed by `flutter run --profile`, ending in =/)
# Records the engine timeline over 3 down/up swipes and prints raster-thread frame times (GPURasterizer::Draw).
D=$1; U=$2
curl -s "${U}setVMTimelineFlags?recordedStreams=%5BDart,Embedder,GC%5D" >/dev/null
curl -s "${U}clearVMTimeline" >/dev/null
for i in 1 2 3; do adb -s $D shell input swipe 540 1700 540 700 250; sleep 1; adb -s $D shell input swipe 540 700 540 1900 250; sleep 1; done
curl -s "${U}getVMTimeline" | python3 -c '
import json,sys,collections
ev=json.load(sys.stdin)["result"]["traceEvents"]
st=collections.defaultdict(list); d=[]; sl=[]
for e in sorted([e for e in ev if e.get("ph") in "BE"],key=lambda e:e["ts"]):
    if e["ph"]=="B": st[e["tid"]].append(e)
    elif st[e["tid"]]:
        b=st[e["tid"]].pop(); t=(e["ts"]-b["ts"])/1000
        if b["name"]=="GPURasterizer::Draw": d.append(t)
        if b["name"]=="Canvas::saveLayer": sl.append(t)
d.sort(); n=len(d)
print(f"raster frames {n}  >8.3ms {sum(x>8.3 for x in d)}  >16.7ms {sum(x>16.7 for x in d)}  >33ms {sum(x>33 for x in d)}  median {d[n//2]:.1f}  max {d[-1]:.1f} ms")
if sl: print(f"saveLayer calls {len(sl)}  >5ms {sum(x>5 for x in sl)}  max {max(sl):.1f} ms")'
