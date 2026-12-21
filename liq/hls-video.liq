#!./liquidsoap
s = mksafe(playlist("~/Videos"))
file.mkdir("/tmp/hls")
# header
def encode(~width, ~height, ~bitrate)
  %ffmpeg(
    format="mpegts",
    %audio(codec="aac", b="128k"),
    %video(codec="libx264", preset="veryfast",
           width=width, height=height, b=bitrate,
           g=50, sc_threshold=0)
  )
end
output.file.hls("/tmp/hls", segment_duration=6., [
    ("360p", encode(width=640, height=360, bitrate="700k")),
    ("720p", encode(width=1280, height=720, bitrate="2500k"))
  ], s)
# footer
