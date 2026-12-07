## Debug helper — single place for conditional debug output.
## Replaces the `when not defined(release): echo ...` blocks
## that were scattered across job.nim / http.nim / base.nim.
import strutils

proc debug*(args: varargs[string, `$`]) =
  when not defined(release):
    echo args.join(" ")
