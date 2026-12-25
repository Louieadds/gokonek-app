#!/bin/bash
# Pictures, short clips and fonts for the mobile view, saved beside it (the page may not load anything from other sites).
set -e
O=$1; mkdir -p "$O/img"; T=$(mktemp -d)
A=https://gokonek-media.b-cdn.net/uploads/photos/2026/12/goauto_; P=https://gokonek.com/content/uploads/goproperty/2026/12/sample_; S=https://gokonek.com/goservices/assets/demo; E=https://gokonek.com/goevents/assets/demo; K=https://gokonek.com/content/uploads/photos/2026/12/gkdemo_
get() { curl -fsSL --retry 2 -A "Mozilla/5.0" -o "$T/x" "$2" && ffmpeg -v error -y -i "$T/x" -vf "scale='min(900,iw)':-2" -q:v 5 "$O/img/$1.jpg" && return; echo "missing $1"; ffmpeg -v error -y -f lavfi -i color=c=0xC9CDD4:s=900x600 -frames:v 1 "$O/img/$1.jpg"; }
i=1; for h in c37615b8f6bb1623650f cc87f084555132ee2625 306da640e70630e5eec0 dc1cd5d2c674fda732f5 a21b3aa9611373615bb9 c67bd45d8cdee0ea8ed8; do get car$i "$A$h.webp"; i=$((i+1)); done
i=1; for h in 430dc0dc5c21cdcb dd8c5d0e1ec6928e 7c9582ae12d72224 300b4fb999e7557e d9e32e4c636ccd55 1d7a68f871825949; do get home$i "$P${h}_t.jpg"; i=$((i+1)); done
get cleaning $S/cleaning.jpg; get moving $S/moving.jpg; get sink $S/sink.jpg; get aircon $S/aircon-cleaning.jpg
get party $E/party.jpg; get music $E/music.jpg; get laptop $E/laptop.jpg; get career $E/career.jpg; get food $E/food.jpg
get laptopfix ${K}computer-technology-5.jpg; get electronics ${K}electronics-equipment-1.jpg; get appliance ${K}appliance-repair-1.jpg; get tools ${K}handyman-services-4.jpg; get pet ${K}pet-services-1.jpg; get plant ${K}plant.jpg
get agarwood https://gokonek-media.b-cdn.net/uploads/agarwood/photos/ag_20261031_090553_9203fd5cbc12148a67a75a803a2cb60c.webp
curl -fsSL --retry 2 -A "Mozilla/5.0" -o "$O/img/logo.png" https://gokonek-media.b-cdn.net/uploads/photos/2026/10/sngine_58b3f1e1d75b2624ce4597c55e045d9a.png || echo "missing logo"
# faces of the made-up members: their first letter on a colour, no real person
F=$(fc-list : file | grep -iE "DejaVuSans-Bold|LiberationSans-Bold" | head -1 | cut -d: -f1)
face() { ffmpeg -v error -y -f lavfi -i "color=c=$3:s=240x240" -vf "drawtext=fontfile=$F:text='$2':fontcolor=white:fontsize=120:x=(w-text_w)/2:y=(h-text_h)/2" -frames:v 1 "$O/img/f_$1.jpg"; }
face you Y 0x8E1230; face marites M 0xB4491F; face jun J 0x1D4F91; face aira A 0x0E7A43; face paolo P 0x6B4F2A; face tess T 0xC2185B; face ben B 0x4D61CF
clip() { ffmpeg -v error -y -loop 1 -i "$O/img/$2.jpg" -f lavfi -i "sine=frequency=330:duration=7" -t 7 -vf "scale=1280:2276:force_original_aspect_ratio=increase,crop=1280:2276,zoompan=z='min(1+on*0.0012,1.25)':d=1:x='(iw-iw/zoom)/2':y='(ih-ih/zoom)/2':s=540x960:fps=25,format=yuv420p" -af volume=0.05 -c:v libx264 -preset veryfast -crf 28 -c:a aac -movflags +faststart "$O/img/$1.mp4"; }
clip reel1 car1; clip reel2 food
ffmpeg -v error -y -f lavfi -i "aevalsrc='0.2*sin(2*PI*t*(262+66*mod(floor(t*2)\,4)))*exp(-2*mod(t\,0.5))':d=12" -b:a 64k "$O/img/song.mp3"
ls -la "$O/img" | tail -50
