P=./ven/bin/python; R=render
$P scene3d/shots.py lay 1080 20 $R 25 68 
$P scene3d/shots.py bao 1080 28 $R 0 36
for f in tart orange strawberry; do $P scene3d/shots.py $f 1080 24 $R 0; done
$P scene3d/stills.py 540 720 28 $R/tiles sesame tanghulu melon nigiri donut cookie egg sausage
for f in tart orange; do $P scene3d/shots.py $f 810 14 $R/m 1-12; done
$P scene3d/shots.py bao 810 14 $R/m 20-35 37-57
$P scene3d/shots.py lay 810 14 $R/m 0-24
$P scene3d/shots.py lay 1080 14 $R 34-67
echo ALLDONE
