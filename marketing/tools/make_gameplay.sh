#!/bin/zsh
# Turn the three source gameplay videos into the four clips the reels loop under the talking head.
#
#   zsh reels/tools/make_gameplay.sh <subway.mp4> <harvest.mp4> <split.mp4>
#
#   game-1.mp4  Subway Surfers       (youtube.com/watch?v=zZ7AimPACzc)
#   game-2.mp4  harvesting short     (youtube.com/shorts/qo57OJPIHGk)
#   game-3.mp4  middle panel  of     (youtube.com/watch?v=Yf3Sw07xT4A)
#   game-4.mp4  right panel   of     the same video
# Reels past 4 cycle back to game-1. Reuse these four for any new short in this portfolio.
#
# Each clip: square crop (subway biased low to keep the runner), 540x540, 45 s from START seconds in, no audio, H.264, faststart.
set -euo pipefail
[[ $# -eq 3 ]] || { print -u2 "usage: $0 <subway> <harvest> <split>"; exit 1; }
OUT=${OUT:-${0:A:h:h}/media}
mkdir -p "$OUT"
START=${START:-8}
LEN=${LEN:-45}

# Panel bounds measured on Yf3Sw07xT4A (1920x1080): subway 0-578 | middle 582-1146 | right 1156-1920.
MID=${MID:-564:1080:582:0}
RIGHT=${RIGHT:-764:1080:1156:0}

clip() { # in out pre-filter(or "") y-bias(0 top .. 1 bottom)
  local pre=${3:+$3,} yb=${4:-0.5}
  ffmpeg -v error -y -ss "$START" -t "$LEN" -i "$1" -an \
    -vf "${pre}crop='min(iw,ih)':'min(iw,ih)':'(iw-min(iw,ih))/2':'(ih-min(iw,ih))*$yb',scale=540:540:flags=lanczos,fps=30" \
    -c:v libx264 -preset slow -crf 28 -pix_fmt yuv420p -movflags +faststart "$OUT/$2"
  print "$2  $(du -h "$OUT/$2" | cut -f1)"
}

clip "$1" game-1.mp4 "" 0.78
clip "$2" game-2.mp4 "" 0.5
clip "$3" game-3.mp4 "crop=$MID" 0.5
clip "$3" game-4.mp4 "crop=$RIGHT" 0.5
