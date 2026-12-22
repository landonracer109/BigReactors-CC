#!/bin/bash
# Runs every brcontrol scenario, split over JOBS processes (default 6).
# LUAJIT=/path/to/luajit if it isn't on your PATH.
cd "$(dirname "$0")/.."
JOBS=${JOBS:-6}; LUAJIT=${LUAJIT:-luajit}
out=$(mktemp -d)
for i in $(seq "$JOBS"); do nice "$LUAJIT" sim/tests.lua "$i/$JOBS" > "$out/$i" 2>&1 & done
wait
grep -h -v ' passed, ' "$out"/*
awk '/ passed, /{p+=$1; f+=$3; n++} END{print p" passed, "f" failed"; exit !(f==0 && n=='"$JOBS"')}' "$out"/*
code=$?; rm -rf "$out"; exit $code
