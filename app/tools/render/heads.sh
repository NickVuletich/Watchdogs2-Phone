#!/bin/zsh
# Renders the portraits: heads.sh <render program> <out folder> <samples> <size>
T=${0:A:h}
for i in {0..23}; do
  y=-14; (( i % 2 )) && y=15
  $1 $T/heads.metal $2 $i $4 $4 $3 $y eye=0,.02,4.6 at=0,-.08,0 fov=19.5 expose=.78 name=w$i
done
