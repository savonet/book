#!./liquidsoap
enable_autocue_metadata()
s = playlist("~/Music")
# header
def f(a, b)
  plan = cross.plan(a, b)
  if b.db_level > -15. then
    starting = plan.starting.{fade_duration = 0.}
    cross.apply(plan.{starting = starting}, a, b)
  else
    cross.apply(plan, a, b)
  end
end
s = cross(f, s)
# footer
output(mksafe(s))
