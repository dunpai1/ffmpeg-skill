#!/bin/sh
# ffmpeg-skill launcher for this machine.
# Usage: ./run.sh <tool>.py [args...]      e.g. ./run.sh probe.py in.mp4 --json-brief
# The system python3 is 3.9.6; every script needs 3.10+, so this pins 3.14.
set -e
tool=$1
shift
here=$(cd "$(dirname "$0")" && pwd)
exec /opt/homebrew/bin/python3.14 "$here/scripts/$tool" "$@"
