## execute_bof: run a Beacon Object File fully in memory (FR-11..FR-13).
## Receives the .o bytes base64-encoded (single or reassembled multi-chunk),
## plus base64-packed Beacon arguments and an entry symbol.
import asyncdispatch
import base64
import ../bof/bof

proc execute*(contents: string, args: string, entry: string): Future[string] {.async.} =
  let bofBytes = decode(contents)
  let argBytes = if args.len > 0: decode(args) else: ""
  result = runBof(bofBytes, entry, argBytes)
