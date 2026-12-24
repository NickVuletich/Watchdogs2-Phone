#!/bin/zsh
# Renders the vehicles: cars.sh <render program> <out folder> <samples> <width> <yaw,...> [scene ...]
T=${0:A:h}; R=$1; O=$2; N=$3; W=$4; Y=$5; shift 5
typeset -A C E
C=(0 .02,.40,.36 1 .85,.50,.01 2 .85,.27,.015 3 .035,.17,.60 4 .78,.02,.15 5 .72,.71,.67 6 .015,.30,.13 7 .85,.52,.01 8 .008,.40,.41)
E=(0 "eye=0,1.25,4.5 at=0,.62,0" 1 "eye=0,1.25,4.5 at=0,.64,0" 2 "eye=0,1.75,7.9 at=0,.72,0" 3 "eye=0,1.75,9.2 at=0,.66,0" 4 "eye=0,1.65,9.1 at=0,.60,0" 5 "eye=0,2.0,10.8 at=0,1.08,0" 6 "eye=0,1.9,11.0 at=0,.98,0" 7 "eye=0,1.75,7.6 at=0,.80,0" 8 "eye=0,1.6,9.1 at=0,.54,0")
(( $# )) || set -- 0 1 2 3 4 5 6 7 8
for i in $@; do $R $T/cars.metal $O $i $W $((W*58/100)) $N $Y color=$C[$i] ${=E[$i]} fov=24 shadow=.85 & (( i % 2 )) && wait; done; wait
