#!/bin/bash
# Prints the build version string, e.g. "v1.0.3-g1a2b3c4" (or the full
# `git describe` output when tags are available).
# The base version comes from project(VERSION ...) in the root CMakeLists.txt.
SRC_DIR=$(dirname "$(dirname "$(readlink -f "$0")")")
BASE=$(sed -n '/^project(/,/)/ s/.*VERSION \([0-9][0-9.]*\).*/\1/p' "$SRC_DIR/CMakeLists.txt" | head -n1)
if DESC=$(git -C "$SRC_DIR" describe --tags 2>/dev/null); then
    echo "$DESC"
else
    # forks / shallow clones may have no tags at all
    echo "v${BASE}-g$(git -C "$SRC_DIR" rev-parse --short HEAD)"
fi
