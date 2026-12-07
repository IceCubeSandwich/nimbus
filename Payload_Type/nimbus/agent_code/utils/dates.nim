## Kill-date check — moved out of job.nim (utility, not job logic).
import times

proc checkDate*(kdate: string): bool =
  if cmp("yyyy-mm-dd", kdate) == 0:
    result = false
  else:
    try:
      let killDate = parse(kdate, "yyyy-MM-dd")
      let curDate = now()
      if killDate <= curDate:
        result = true
      else:
        result = false
    except CatchableError:
      # Unparseable / placeholder kill date — keep running
      result = false
