#!/usr/bin/env bash
# Cuts seven raw phone screen recordings into the Worlds preview loop for one theme and encodes it (19 s, 1140 frames, 960x1954, 60 fps, H.264 level 4.2).
#   tools/showcase/build-loop.sh <dark|light> <take-dir> [out.mp4]
# <take-dir> holds 1.mp4 ... 7.mp4: the raw 1080x2340 recordings, one per clip. Optional <take-dir>/start.txt: seconds to skip at the start of each take,
# one line per clip (the recording starts a moment before the gestures do); default 0. Output default: app/src/main/assets/showcase/worlds_<theme>.mp4.
# The phone is locked to 60 Hz while recording (see record.sh), so a take has a frame per 60 Hz step (VFR, a frame per change): it is held to a steady 60 and cut,
# never blended. (Blending a 90 Hz take down to 60 made ghost double images of moving tiles, which showed when the video was held mid-motion.)
# The still lead-in of a take is a single frame (nothing changes), so the take is held to 60 fps first and cut after, or the cut would drop it.
# The crop drops the status bar (100 px) and the gesture strip (42 px); clips 1-6 are 150 frames (2.5 s), clip 7 is 240 (4 s). Every clip must end on a still picture.
set -euo pipefail
theme=${1:?dark or light}; dir=${2:?folder with 1.mp4 ... 7.mp4}
out=${3:-"$(dirname "$0")/../../app/src/main/assets/showcase/worlds_$theme.mp4"}
frames=(150 150 150 150 150 150 240)
inputs=(); filter=""; join=""
for i in 1 2 3 4 5 6 7; do
  start=$(sed -n "${i}p" "$dir/start.txt" 2>/dev/null || true); start=${start:-0}
  inputs+=(-i "$dir/$i.mp4")
  filter+="[$((i-1)):v]crop=1080:2198:0:100,scale=960:1954:flags=lanczos,fps=60,trim=start=$start,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=5,trim=end_frame=${frames[$((i-1))]},setpts=N/60/TB[v$i];"
  join+="[v$i]"
done
ffmpeg -v error -y "${inputs[@]}" -filter_complex "${filter}${join}concat=n=7:v=1:a=0,settb=1/15360,setpts=N*256[v]" -map "[v]" \
  -fps_mode cfr -r 60 -video_track_timescale 15360 -c:v libx264 -profile:v high -pix_fmt yuv420p -level 4.2 -crf 21 -maxrate 8M -bufsize 8M -bf 0 -g 60 -refs 3 \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv -movflags +faststart -an "$out"
n=$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$out")
[ "$n" = 1140 ] || { echo "expected 1140 frames, got $n: a take is shorter than its clip" >&2; exit 1; }
# Every clip ends on a still picture: nothing changes over its last 5 frames.
# (Mean absolute luma change between neighbouring frames of the decoded picture; signalstats' YDIF reported phantom spikes on the encoded loop.)
ffmpeg -v error -i "$out" -vf "scale=135:-1:flags=area,format=gray" -f rawvideo - | python3 -I -c '
import sys
data = sys.stdin.buffer.read(); size = len(data) // 1140
def change(i): return sum(abs(x - y) for x, y in zip(data[(i - 1) * size:i * size], data[i * size:(i + 1) * size])) / size
moving = [c + 1 for c, end in enumerate([150, 300, 450, 600, 750, 900, 1140]) if max(change(i) for i in range(end - 5, end)) > 0.3]
sys.exit(f"clips still moving at their last frame: {moving}") if moving else None'
echo "$out: $n frames"
