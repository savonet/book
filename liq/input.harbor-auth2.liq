#!./liquidsoap
# header
def auth(login)
  process.test("./harbor-auth", args=[login.user, login.password])
end
s = input.harbor("live", auth=auth)
# footer
output(s)
