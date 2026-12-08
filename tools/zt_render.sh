#!/usr/bin/env bash
# Plays every 灶台乱斗 level by itself: a headless run of each for the result, and a short recorded stretch of each to look at.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview/lv
if [ -f tools/zt_sweep ]; then
  : > preview/sim.txt
  k=0
  for n in 1 2 3 4 5 6 7 8 9 10 11 12 13; do
    for h in $(cat tools/zt_sweep); do
      ( timeout 240 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 9000 res://zt_game.tscn -- --demo --fast=4 --level=$n --hpk=$h --limit=900 2>&1 | grep -a "ZTGAME.*\(WON\|LOST\|TIMEOUT\)\|SCRIPT\|Tween\|ERROR: [A-Z]" | sort | uniq -c | head -n 6 > preview/lv/s_${n}_$h.txt ) &
      k=$((k+1)); if (( k % 4 == 0 )); then wait; fi
    done
  done
  wait
  for n in 1 2 3 4 5 6 7 8 9 10 11 12 13; do for h in $(cat tools/zt_sweep); do echo "L$n hp=$h $(cat preview/lv/s_${n}_$h.txt | tr '\n' ' ')" >> preview/sim.txt; done; done
  rm -rf preview/lv
  cat preview/sim.txt
  exit 0
fi
for n in 1 2 3 4 5 6 7 8 9 10 11 12 13; do
  ( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 9000 res://zt_game.tscn -- --demo --fast=4 --level=$n --limit=1000 2>&1 | grep -a "ZTGAME\|ERROR\|SCRIPT\|at:" | grep -a -v "wave=\|Parameter \"m\"\|mesh_storage" | tail -n 12 > preview/lv/sim_$n.txt; echo "exit ${PIPESTATUS[0]}" >> preview/lv/sim_$n.txt ) &
  if (( n % 4 == 0 )); then wait; fi
done
wait
: > preview/sim.txt
for n in 1 2 3 4 5 6 7 8 9 10 11 12 13; do echo "== level $n" >> preview/sim.txt; cat preview/lv/sim_$n.txt >> preview/sim.txt; done
: > preview/lv/list.txt
for n in 1 2 3 4 5 6 7 8 9 10 11 12 13; do
  xvfb-run -a -s "-screen 0 1280x720x24" timeout 300 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 --write-movie preview/lv/raw.avi --quit-after 270 res://zt_game.tscn -- --demo --fast=4 --level=$n > preview/lv/log_$n.txt 2>&1
  if [ -s preview/lv/raw.avi ]; then
    ffmpeg -loglevel error -y -i preview/lv/raw.avi -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an preview/lv/l$n.mp4
    ffmpeg -loglevel error -y -sseof -0.5 -i preview/lv/l$n.mp4 -frames:v 1 -q:v 3 preview/lv/shot_$n.jpg
    echo "file 'l$n.mp4'" >> preview/lv/list.txt
  fi
  grep -a "SCRIPT\|ERROR" preview/lv/log_$n.txt | grep -a -v "leaked\|never freed\|still in use\|vsync" | head -n 5 > preview/lv/err_$n.txt
  rm -f preview/lv/raw.avi preview/lv/log_$n.txt
done
( cd preview/lv && ffmpeg -loglevel error -y -f concat -safe 0 -i list.txt -c copy ../zt_levels.mp4 )
cat preview/lv/err_*.txt > preview/errors.txt
rm -f preview/lv/l*.mp4 preview/lv/sim_*.txt preview/lv/err_*.txt preview/lv/list.txt
ls -la preview preview/lv
