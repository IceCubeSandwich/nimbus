## Unit tests for the COFF parser and relocation engine (M1, NFR-3).
## Pure Nim, runs on any platform: `nim r tests/test_coff.nim <dir-with-.o-files>`
import std/[random, os, strutils, sequtils]
import ../coff

var failures = 0

proc check(cond: bool, label: string) =
  if cond:
    echo "  [PASS] ", label
  else:
    echo "  [FAIL] ", label
    inc failures

proc resolver(name: string): uint64 =
  ## Deterministic fake address space for external symbols.
  if name.startsWith("__imp_Beacon"):
    0x00007FF000000000'u64 + cast[uint64](name.len * 0x1000)
  elif name.startsWith("__imp_"):
    0x00007FF100000000'u64 + cast[uint64](name.len * 0x1000)
  else:
    0

proc testParseAndRelocate(path: string) =
  echo "[*] ", path
  let data = cast[seq[byte]](readFile(path))
  let img = parseCoff(data)
  check(img.sections.len > 0, "sections parsed: " & $img.sections.len)
  check(img.symbols.len > 0, "symbols parsed: " & $img.symbols.len)
  let entry = findEntry(img, "go")
  check(entry >= 0, "entry 'go' found at image offset " & $entry)
  check(findEntry(img, "definitely_not_here") < 0,
        "missing entry reported as -1")
  check(entryCandidates(img).len > 0, "entry candidates listed")
  let externals = countExternalRefs(img)
  echo "    sections: ", img.sections.mapIt(it.name & "(" & $it.runtimeSize & ")").join(" ")
  echo "    external refs: ", externals, ", mapped size: ", mappedSize(img)

  let total = mappedSize(img)
  let mem = cast[ptr byte](alloc0(total))
  for sec in img.sections:
    if sec.rawSize > 0:
      copyMem(cast[ptr byte](cast[uint](mem) + cast[uint](sec.runtimeOffset)),
              unsafeAddr data[sec.rawOffset], sec.rawSize)
  try:
    let base = cast[uint64](mem)
    applyRelocations(img, base, mem, total, resolver)
    check(true, "relocations applied")
  finally:
    dealloc(mem)

  # Unknown external symbol must raise a clear error
  var unknownResolver = proc(name: string): uint64 = 0'u64
  let mem2 = cast[ptr byte](alloc0(total))
  try:
    applyRelocations(img, cast[uint64](mem2), mem2, total, unknownResolver)
    check(false, "unresolved external must raise")
  except BofError as e:
    check(e.msg.startsWith("unresolved external symbol"),
          "unresolved external error: " & e.msg)
  except CatchableError as e:
    check(false, "wrong exception type: " & e.msg)
  finally:
    dealloc(mem2)

proc testFuzz(path: string) =
  echo "[*] fuzzing with truncated/garbage inputs"
  let good = cast[seq[byte]](readFile(path))
  var rng = initRand(1337)
  var okCount, errCount = 0
  for i in 1 .. 400:
    var input: seq[byte]
    case i mod 3
    of 0:
      # random-length prefix of a real object
      input = good[0 ..< rng.rand(good.len)]
    of 1:
      # random prefix + random garbage tail
      input = good[0 ..< rng.rand(good.len)]
      for j in 0 ..< rng.rand(64):
        input.add(cast[byte](rng.rand(255)))
    else:
      # pure garbage with plausible header size
      for j in 0 ..< rng.rand(512):
        input.add(cast[byte](rng.rand(255)))
    try:
      let img = parseCoff(input)
      # If it parsed, relocation must not crash either
      let total = mappedSize(img)
      let mem = cast[ptr byte](alloc0(max(total, 1)))
      try:
        applyRelocations(img, cast[uint64](mem), mem, total, resolver)
      finally:
        dealloc(mem)
      inc okCount
    except CatchableError:
      inc errCount
    except Defect:
      check(false, "Defect raised on fuzz input " & $i)
      return
  check(true, "fuzz survived: " & $errCount & " rejected, " & $okCount &
        " parsed without crash")

proc main =
  var dir = "."
  if paramCount() >= 1:
    dir = paramStr(1)
  testParseAndRelocate(dir / "whoami.x64.o")
  testParseAndRelocate(dir / "ipconfig.x64.o")
  testFuzz(dir / "whoami.x64.o")
  if failures > 0:
    echo "\n[FAILURES] ", failures
    quit(1)
  echo "\n[ALL TESTS PASSED]"

main()
