#!./liquidsoap
# Typechecks, but fails when run: input.srt and output.pulseaudio both pace the clock.
# header
output.pulseaudio(mksafe(input.srt()))
