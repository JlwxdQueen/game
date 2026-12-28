#!/bin/sh
set -eu
cd "$(dirname "$0")/.." || exit 1
exec ./dev playtest character
