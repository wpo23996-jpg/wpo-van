#!/bin/bash
# rebuild 8 dessert heroes with Mixamo anims + weapons into /tmp/rig/mx
B=/tmp/bpyenv/bin/python; R=/tmp/rscripts/build_dessert.py; O=/tmp/rig/mx; G=/mnt/project-files/zt_dessert/glb; W=/tmp/rscripts/weapon2.py
cd /tmp
$B $R -- MadameBrulee 0 $O/MadameBrulee.glb /tmp/rig2 rew rot smoothback mx skirt=0.3,0.7,0.9 walkabd=24 2>&1 | grep -E "Error|Trace" -A2
for n in JellyJab BrainFreeze Floss; do $B $R -- $n 0 $O/$n.glb /tmp/rig2 rew rot mx 2>&1 | grep -E "Error|Trace" -A2; done
for n in CaptainWobble Molten; do $B $R -- $n 1 $O/$n.glb /tmp/rig mx $([ $n = Molten ] && echo walkabd=28) $([ $n = CaptainWobble ] && echo abd=18 akimbo walkabd=26) 2>&1 | grep -E "Error|Trace" -A2; done
for n in Fizzy GrandpaFruitcake; do $B $R -- $n 0 $O/$n.glb /tmp/rig mx walkabd=22 2>&1 | grep -E "Error|Trace" -A2; done
run(){ $B $W -- $1 "$2" $3 $4 $O/$1_w.glb "${@:5}" 2>&1 | grep -E "Error|Trace" -A2; }
run CaptainWobble $G/武器_果冻模具拳套_可直接用.glb glove2 0.16 gc=0.025
run JellyJab $G/武器_甜甜圈拳套_可直接用.glb glove2 0.24 gc=0.04
run Fizzy $G/武器_汽水罐_可直接用.glb hold 0.2
run MadameBrulee $G/武器_烤盘_可用_进游戏调亮.glb tray 0.26 lift=0.6 metal=0.6
run GrandpaFruitcake $G/武器_拐杖_可直接用.glb cane 0.5
run BrainFreeze $G/武器_冰铲_可用_进游戏加金属.glb scoop 0.32 lift=0.65 metal=0.7 tilt=60
run Molten $G/武器_喷火枪_可用_进游戏加金属.glb torch 0.3 gz=0.75
run Floss $G/武器_棉花糖棒_可直接用.glb wand 0.3 tilt=60
echo ALLDONE
