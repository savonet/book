#!./liquidsoap
# header
s = crossfade(sine())
output.dummy(fallible=true, s)
# footer
