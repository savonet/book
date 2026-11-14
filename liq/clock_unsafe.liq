#!./liquidsoap
# Typechecks, but fails when run: input.alsa and output.pulseaudio both pace the clock.
s = input.alsa()
output.pulseaudio(s)