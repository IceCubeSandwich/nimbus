## Public BOF execution API for Nimbus commands (FR-1, FR-8, G5).
##
## All commands (generic execute_bof and typed wrappers) funnel through
## runBof. On non-Windows builds this compiles to a stub that returns the
## documented "Windows only" error string.
import strutils
import coff  # exported for tests and error types

when defined(windows):
  import loader

proc runBof*(bofData: string, entryName: string, args: string): string =
  ## Execute a COFF/BOF with Beacon-compatible argument passing and return
  ## the captured output. On failure returns (never raises) a string with
  ## an "Error: " prefix so the beacon stays alive (NFR-3).
  when defined(windows):
    when not defined(amd64):
      return "Error: BOF execution is only supported on x64 agents"
    try:
      result = runBofWindows(bofData.toOpenArrayByte(0, bofData.high), entryName,
                             args.toOpenArrayByte(0, args.high))
    except BofError as e:
      result = "Error: " & e.msg
    except CatchableError as e:
      result = "Error: unexpected failure while executing BOF: " & e.msg
  else:
    result = "Error: BOF execution is only supported on Windows agents"
