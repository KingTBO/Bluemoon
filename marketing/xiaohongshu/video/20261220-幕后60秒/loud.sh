#!/bin/sh
# 小红书版（Tengbo 2026-12-16：「同样的音量 在iPhone上就很好 放在小红书上突然音量暴增」）
# 先跑完 make.mjs（out/voice.wav、out/*.mp4 都在），再：sh loud.sh <音乐 wav>
# 每句人声拉到一样响 → 轻压缩 → 混音乐 → 整条 -13 LUFS、峰值约 -1.4 dBFS、44.1 kHz，让平台没理由再往上拉。
set -e
B="$1"; cd "$(dirname "$0")"
python3 -I level.py out/voice.wav out/voice-level.wav
f='[0:a]acompressor=threshold=-26dB:ratio=3:attack=8:release=150:knee=6,aformat=sample_rates=48000:channel_layouts=stereo[vc];[1:a]aformat=sample_rates=48000:channel_layouts=stereo,volume=5dB,afade=t=out:st=47.8:d=1.2[b];[vc]asplit[v][sc];[b][sc]sidechaincompress=threshold=0.05:ratio=2:attack=150:release=700[bd];[v][bd]amix=inputs=2:normalize=0'
L=$(ffmpeg -hide_banner -nostats -i out/voice-level.wav -i "$B" -filter_complex "$f,ebur128" -f null - 2>&1 | grep -A3 Summary | grep -oP 'I:\s+\K-?[\d.]+')
G=$(python3 -c "print(-13-($L))")
ffmpeg -y -v error -i out/voice-level.wav -i "$B" -filter_complex "$f,volume=${G}dB,aresample=192000,alimiter=limit=0.85:attack=2:release=60:level=false,aresample=44100:resampler=soxr" -c:a pcm_s24le out/mix-13.wav
for m in out/20261220-幕后60秒.mp4 out/20261220-幕后60秒-2倍.mp4; do
  [ -f "$m" ] && ffmpeg -y -v error -i "$m" -i out/mix-13.wav -map 0:v -map 1:a -c:v copy -c:a aac -b:a 256k -ar 44100 -movflags +faststart -shortest "${m%.mp4}-小红书版.mp4"
done
