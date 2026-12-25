#!./liquidsoap
radio = playlist("~/Music")
# header
count_lock = atomic.lock()

def count_track(_)
  def update()
    n = file.exists("count") ? int_of_string(file.contents("count")) : 0
    file.write(data=string(n + 1), "count")
  end
  atomic(lock=count_lock, update)
end
radio.on_track(synchronous=false, count_track)
# footer
output(mksafe(radio))
