#!./liquidsoap
# header
radio = playlist("~/Music")
playing = ref([])

def publish()
  data = json.stringify(playing())
  ignore(http.post("https://www.example.com/playing", data=data))
end
task = thread.task(publish)

def handle_metadata(m)
  playing := m
  task.wake_up()
end
radio.on_metadata(synchronous=true, handle_metadata)
# footer
output(mksafe(radio))
