## Standalone harness around runBof for M1 validation.
##
##   harness <file.o> [entry] [hexargs]
##
## Build for Windows (from agent_code/):
##   nim c -d:release --os:windows --cpu:amd64 -o:harness.exe bof/tests/harness.nim
## On non-Windows builds it exercises the documented "Windows only" stub.
import std/[os, strutils]
import bof/bof

proc main =
  if paramCount() < 1:
    echo "usage: harness <file.o> [entry] [hexargs]"
    quit(1)
  let bofData = readFile(paramStr(1))
  let entry = if paramCount() >= 2: paramStr(2) else: "go"
  var args = ""
  if paramCount() >= 3:
    for i in countup(0, paramStr(3).len - 2, 2):
      args.add(char(parseHexInt(paramStr(3)[i .. i + 1])))
  let output = runBof(bofData, entry, args)
  echo output

main()
