#!./liquidsoap
jingles = playlist("jingles")
music = playlist("~/Music")
live = input.harbor("live")
# header
radio = fallback([live, rotate([jingles, music.{weight = 4}])])
# footer
output(mksafe(radio))
