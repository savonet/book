#!./liquidsoap
# header
def count_files(dir)
  process.read("find #{process.quote(dir)} -type f | wc -l")
end
# footer
print(count_files("/tmp"))
