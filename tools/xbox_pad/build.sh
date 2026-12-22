#!/usr/bin/env bash
# Rebuilds the xbox_pad helper after a change to xbox_pad.c (needs Apple's Command Line Tools).
set -eu
cd "$(dirname "$0")"
clang -O2 -Wall -mmacosx-version-min=11.0 xbox_pad.c -o xbox_pad -framework IOKit -framework CoreFoundation
