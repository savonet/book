#!./liquidsoap
# header
s = sleeper(delay=1.1, sine())
output.dummy(s)
