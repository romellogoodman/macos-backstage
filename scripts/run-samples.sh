#!/bin/zsh
# Compile and run every sample (or the ones named), saving stdout to samples/<Name>/output.txt.
# Only run this on a Mac you're happy to poke at: samples are read-only unless their README says otherwise.
set -u
cd "${0:A:h}/../samples"
build=$(mktemp -d)
for dir in ${@:-*(/)}; do
  dir=${dir%/}
  src=$dir/main.swift
  [[ -f $src ]] || src=$dir/main.m
  [[ -f $src ]] || src=$dir/main.c
  [[ -f $src ]] || continue
  if [[ $src == *.swift ]]; then
    swiftc -O "$src" -o "$build/$dir" 2> "$build/$dir.err" || { echo "✗ $dir (compile)"; head -5 "$build/$dir.err"; continue; }
  else
    clang -fobjc-arc -Wno-everything -framework Foundation -framework AppKit "$src" -o "$build/$dir" 2> "$build/$dir.err" || { echo "✗ $dir (compile)"; head -5 "$build/$dir.err"; continue; }
  fi
  if timeout 30 "$build/$dir" > "$dir/output.txt" 2>&1; then echo "✓ $dir"; else echo "✗ $dir (exit $?)"; tail -3 "$dir/output.txt"; fi
done
rm -rf "$build"
