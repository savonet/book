#!/usr/bin/env liquidsoap
s = playlist("~/Music")
# header
s = fade.in(track_sensitive=true, duration=4., type="sin", s)
s = fade.out(track_sensitive=true, s)
# footer
output(s)
