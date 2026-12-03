#!/usr/bin/env bash
# Cuts seven raw phone screen recordings into the Worlds preview loop for one theme and encodes it (17.867 s, 1072 frames, 960x1952, 60 fps, H.264 level 4.2),
# plus a <out>_lite.mp4 copy at 640x1296 (level 4.1) for phones whose hardware decoder is not rated for 960x1952 at 60 fps.
#   tools/showcase/build-loop.sh <dark|light> <take-dir> [out.mp4]
# <take-dir> holds 1.mp4 ... 7.mp4: the raw 1080x2340 recordings, one per clip. Optional <take-dir>/start.txt: seconds to skip at the start of each take,
# one line per clip (the recording starts a moment before the gestures do); default 0. Output default: app/src/main/assets/showcase/worlds_<theme>.mp4.
# The phone is locked to 60 Hz while recording (see record.sh), so a take has a frame per 60 Hz step (VFR, a frame per change): it is held to a steady 60 and cut,
# never blended. (Blending a 90 Hz take down to 60 made ghost double images of moving tiles, which showed when the video was held mid-motion.)
# The still lead-in of a take is a single frame (nothing changes), so the take is held to 60 fps first and cut after, or the cut would drop it.
# The crop drops the status bar (100 px) and the gesture strip (44 px), so 1080x2196 scales exactly to 960x1952 (a multiple of 16: no decoder crop).
# Clips 1-5 are 150 frames (2.5 s); clip 6 is 82, cut on the Bookmarked tap (the sheet enters next frame); clip 7 is 240 (4 s).
# Every clip but 6 must end on a still picture.
# The top band is baked in: the two clean rows just below it are repeated up to the top of the frame (240 px for clips 1-2, 170 px for clips 3-7), so each
# frame hides its own top controls and headings on exactly that frame, and the band dims with the frame (the sort sheet).
set -euo pipefail
theme=${1:?dark or light}; dir=${2:?folder with 1.mp4 ... 7.mp4}
out=${3:-"$(dirname "$0")/../../app/src/main/assets/showcase/worlds_$theme.mp4"}
frames=(150 150 150 150 150 82 240)
inputs=(); filter=""; join=""
for i in 1 2 3 4 5 6 7; do
  start=$(sed -n "${i}p" "$dir/start.txt" 2>/dev/null || true); start=${start:-0}
  inputs+=(-i "$dir/$i.mp4")
  band=$([ "$i" -le 2 ] && echo 240 || echo 170)
  filter+="[$((i-1)):v]crop=1080:2196:0:100,scale=960:1952:flags=lanczos,split[s$i][r$i];[r$i]crop=960:2:0:$band,scale=960:$band:flags=neighbor[b$i];[s$i][b$i]overlay=0:0,fps=60,trim=start=$start,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=5,trim=end_frame=${frames[$((i-1))]},setpts=N/60/TB[v$i];"
  join+="[v$i]"
done
lite=${out%.mp4}_lite.mp4
common=(-fps_mode cfr -r 60 -video_track_timescale 15360 -c:v libx264 -profile:v high -pix_fmt yuv420p -crf 21 -bf 0 -g 60 -refs 3
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv -movflags +faststart -an)
ffmpeg -v error -y "${inputs[@]}" -filter_complex "${filter}${join}concat=n=7:v=1:a=0,settb=1/15360,setpts=N*256,split[full][s];[s]scale=640:1296:flags=lanczos[lite]" \
  -map "[full]" "${common[@]}" -level 4.2 -maxrate 8M -bufsize 8M "$out" \
  -map "[lite]" "${common[@]}" -level 4.1 -maxrate 6M -bufsize 6M "$lite"
for f in "$out" "$lite"; do
  n=$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$f")
  [ "$n" = 1072 ] || { echo "$f: expected 1072 frames, got $n: a take is shorter than its clip" >&2; exit 1; }
done
# Every clip but 6 ends on a still picture: nothing changes over its last 5 frames.
# (Mean absolute luma change between neighbouring frames of the decoded picture; signalstats' YDIF reported phantom spikes on the encoded loop.)
ffmpeg -v error -i "$out" -vf "scale=135:-1:flags=area,format=gray" -f rawvideo - | python3 -I -c '
import itertools, sys
frames = list(map(int, sys.argv[1:])); ends = list(itertools.accumulate(frames))
data = sys.stdin.buffer.read(); size = len(data) // ends[-1]
def change(i): return sum(abs(x - y) for x, y in zip(data[(i - 1) * size:i * size], data[i * size:(i + 1) * size])) / size
moving = [c + 1 for c, end in enumerate(ends) if c != 5 and max(change(i) for i in range(end - 5, end)) > 0.3]
sys.exit(f"clips still moving at their last frame: {moving}") if moving else None' "${frames[@]}"
echo "$out, $lite: $n frames"
