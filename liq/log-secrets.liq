#!./liquidsoap
radio = playlist("~/Music")
# header
radio_pass = environment.get("RADIO_PASS")
settings.log.secrets := [radio_pass]
output.icecast(%mp3, mount="my-radio.mp3", password=radio_pass, radio)
# footer
