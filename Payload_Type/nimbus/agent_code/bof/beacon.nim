## Beacon compatibility layer, ported from NiCOFF's BeaconFunctions.nim and
## mirrored on trustedsec's beacon_compatibility.c semantics (FR-5, FR-20).
##
## Layout notes (differences vs NiCOFF, both required for real BOFs):
##  - datap/formatp fields are int32, matching beacon.h exactly. NiCOFF used
##    Nim's 64-bit `int`, which corrupts the struct layout for BOFs that
##    allocate these structs themselves on their own stack.
##  - BeaconPrintf/BeaconOutput append to a binary-safe growable buffer that
##    the loader drains after the entry returns (FR-6). Nothing is written
##    to stdout.
##  - BeaconUseToken/BeaconRevertToken are documented no-ops this pass
##    (FR-10); wrappers whose upstream tools rely on them must note it.
when defined(windows):
  import winim/lean
  import strutils

  type
    Datap* {.packed.} = object
      original*: ptr char
      buffer*: ptr char
      length*: int32
      size*: int32

    Formatp* {.packed.} = object
      original*: ptr char
      buffer*: ptr char
      length*: int32
      size*: int32

  # Accumulated Beacon output (FR-6). Binary-safe: pure byte buffer.
  var
    beaconOutputBuf: ptr char = nil
    beaconOutputSize: int = 0   # bytes used
    beaconOutputCap: int = 0    # bytes allocated

  proc beaconAppendOutput(data: pointer, len: int) =
    if len <= 0:
      return
    if beaconOutputSize + len + 1 > beaconOutputCap:
      let newCap = max((beaconOutputCap * 3) div 2, beaconOutputSize + len + 64)
      beaconOutputBuf = cast[ptr char](realloc(beaconOutputBuf, newCap))
      beaconOutputCap = newCap
    copyMem(cast[pointer](cast[uint](beaconOutputBuf) + cast[uint](beaconOutputSize)), data, len)
    beaconOutputSize += len
    (cast[ptr char](cast[uint](beaconOutputBuf) + cast[uint](beaconOutputSize)))[] = '\0'

  proc drainBeaconOutput*(): string =
    ## Return everything BeaconPrintf/BeaconOutput accumulated and reset.
    if beaconOutputSize > 0:
      result = newString(beaconOutputSize)
      copyMem(addr result[0], beaconOutputBuf, beaconOutputSize)
    beaconOutputSize = 0

  # varargs support (msvcrt printf family), same approach as NiCOFF
  type va_list* {.importc: "va_list", header: "<stdarg.h>".} = object
  proc va_start(ap: va_list, param: pointer) {.importc, header: "<stdarg.h>".}
  proc va_end(ap: va_list) {.importc, header: "<stdarg.h>".}
  proc vsnprintf(buffer: cstring; size: cint; fmt: cstring; args: va_list): cint
    {.importc, dynlib: "msvcrt".}

  # ---------------------------------------------------------------- data API

  proc BeaconDataParse(parser: ptr Datap, buffer: ptr char, size: int32)
      {.stdcall.} =
    if parser == nil:
      return
    parser.original = buffer
    parser.buffer = buffer
    # First int32 of the blob is the total size (beacon arg convention)
    parser.length = size - 4
    parser.size = size - 4
    parser.buffer = cast[ptr char](cast[int](parser.buffer) + 4)

  proc BeaconDataInt(parser: ptr Datap): int32 {.stdcall.} =
    if parser.length < 4:
      return 0
    copyMem(addr result, parser.buffer, 4)
    parser.length -= 4
    parser.buffer = cast[ptr char](cast[int](parser.buffer) + 4)

  proc BeaconDataShort(parser: ptr Datap): int16 {.stdcall.} =
    if parser.length < 2:
      return 0
    copyMem(addr result, parser.buffer, 2)
    parser.length -= 2
    parser.buffer = cast[ptr char](cast[int](parser.buffer) + 2)

  proc BeaconDataLength(parser: ptr Datap): int32 {.stdcall.} =
    parser.length

  proc BeaconDataExtract(parser: ptr Datap, size: ptr int32): ptr char
      {.stdcall.} =
    var length: int32 = 0
    if parser.length < 4:
      return nil
    copyMem(addr length, parser.buffer, 4)
    parser.buffer = cast[ptr char](cast[int](parser.buffer) + 4)
    result = parser.buffer
    if result == nil:
      return nil
    parser.length -= 4
    parser.length -= length
    parser.buffer = cast[ptr char](cast[int](parser.buffer) + length)
    if size != nil:
      size[] = length

  # --------------------------------------------------------------- format API

  proc BeaconFormatAlloc(format: ptr Formatp, maxsz: int32) {.stdcall.} =
    if format == nil:
      return
    format.original = cast[ptr char](alloc0(maxsz))
    format.buffer = format.original
    format.length = 0
    format.size = maxsz

  proc BeaconFormatReset(format: ptr Formatp) {.stdcall.} =
    zeroMem(format.original, format.size)
    format.buffer = format.original
    format.length = format.size

  proc BeaconFormatFree(format: ptr Formatp) {.stdcall.} =
    if format == nil:
      return
    if format.original != nil:
      dealloc(format.original)
      format.original = nil
    format.buffer = nil
    format.length = 0
    format.size = 0

  proc BeaconFormatAppend(format: ptr Formatp, text: ptr char, len: int32)
      {.stdcall.} =
    if format.length + len > format.size:
      return
    copyMem(format.buffer, text, len)
    format.buffer = cast[ptr char](cast[int](format.buffer) + len)
    format.length += len

  proc BeaconFormatPrintf(format: ptr Formatp, fmt: ptr char)
      {.stdcall, varargs.} =
    var args: va_list
    va_start(args, fmt)
    let length = vsnprintf(nil, 0, fmt, args)
    va_end(args)
    if length < 0:
      return
    if format.length + length > format.size:
      return
    va_start(args, fmt)
    discard vsnprintf(cast[cstring](format.buffer), length + 1, fmt, args)
    va_end(args)
    format.length += length
    format.buffer = cast[ptr char](cast[int](format.buffer) + length)

  proc BeaconFormatToString(format: ptr Formatp, size: ptr int32): ptr char
      {.stdcall.} =
    if size != nil:
      size[] = format.length
    format.original

  proc swapEndianess(indata: uint32): uint32 =
    let b = cast[array[4, uint8]](indata)
    cast[uint32]([b[3], b[2], b[1], b[0]])

  proc BeaconFormatInt(format: ptr Formatp, value: int32) {.stdcall.} =
    if format.length + 4 > format.size:
      return
    let outdata = swapEndianess(cast[uint32](value))
    copyMem(format.buffer, unsafeAddr outdata, 4)
    format.length += 4
    format.buffer = cast[ptr char](cast[int](format.buffer) + 4)

  # --------------------------------------------------------------- output API

  proc BeaconPrintf(typeArg: int32, fmt: ptr char) {.stdcall, varargs.} =
    var args: va_list
    va_start(args, fmt)
    let length = vsnprintf(nil, 0, fmt, args)
    va_end(args)
    if length < 0:
      return
    let chunk = cast[ptr char](alloc(length + 1))
    va_start(args, fmt)
    discard vsnprintf(cast[cstring](chunk), length + 1, fmt, args)
    va_end(args)
    beaconAppendOutput(chunk, length)
    dealloc(chunk)

  proc BeaconOutput(typeArg: int32, data: ptr char, len: int32)
      {.stdcall.} =
    beaconAppendOutput(data, len)

  # ---------------------------------------------------------------- token API
  # Documented no-ops this pass (FR-10).

  proc BeaconUseToken(token: HANDLE): BOOL {.stdcall.} = TRUE

  proc BeaconRevertToken() {.stdcall.} = discard

  proc BeaconIsAdmin(): BOOL {.stdcall.} =
    var token: HANDLE = 0
    var elevation: TOKEN_ELEVATION
    var retLen: DWORD = 0
    if OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, addr token) == 0:
      return FALSE
    var elevated: DWORD = 0
    # winim exposes TOKEN_INFORMATION_CLASS as a plain int32 without the
    # enum constants; TokenElevation == 20
    if GetTokenInformation(token, cast[TOKEN_INFORMATION_CLASS](20), addr elevation,
        cast[DWORD](sizeof(elevation)), addr retLen) != 0:
      elevated = elevation.TokenIsElevated
    result = cast[BOOL](elevated)
    CloseHandle(token)

  # ------------------------------------------------------------- spawn/inject

  proc BeaconGetSpawnTo(x86: BOOL, buffer: ptr char, length: int32)
      {.stdcall.} =
    if buffer == nil:
      return
    let path = if x86 != 0:
        "C:\\Windows\\SysWOW64\\rundll32.exe"
      else:
        "C:\\Windows\\System32\\rundll32.exe"
    if path.len > length:
      return
    copyMem(buffer, unsafeAddr path[0], path.len)

  proc BeaconSpawnTemporaryProcess(x86: BOOL, ignoreToken: BOOL,
      sInfo: ptr STARTUPINFOA, pInfo: ptr PROCESS_INFORMATION): BOOL
      {.stdcall.} =
    let cmd: cstring = if x86 != 0:
        "C:\\Windows\\SysWOW64\\rundll32.exe"
      else:
        "C:\\Windows\\System32\\rundll32.exe"
    CreateProcessA(nil, cast[LPSTR](cmd), nil, nil, TRUE, CREATE_NO_WINDOW,
                   nil, nil, sInfo, pInfo)

  # Injection entry points are intentionally inert (documented no-ops).
  proc BeaconInjectProcess(hProc: HANDLE, pid: int32, payload: ptr char,
      pLen: int32, pOffset: int32, arg: ptr char, aLen: int32) {.stdcall.} =
    discard

  proc BeaconInjectTemporaryProcess(pInfo: ptr PROCESS_INFORMATION,
      payload: ptr char, pLen: int32, pOffset: int32, arg: ptr char,
      aLen: int32) {.stdcall.} =
    discard

  proc BeaconCleanupProcess(pInfo: ptr PROCESS_INFORMATION) {.stdcall.} =
    if pInfo == nil:
      return
    CloseHandle(pInfo.hThread)
    CloseHandle(pInfo.hProcess)

  proc toWideChar(src: ptr char, dst: ptr char, max: int32): BOOL
      {.stdcall.} =
    if src == nil or dst == nil:
      return FALSE
    cast[BOOL](MultiByteToWideChar(CP_ACP, 0, cast[LPCSTR](src), -1,
                                   cast[LPWSTR](dst), cast[cint](max) div 2))

  # ---------------------------------------------------------- function table

  var functionTable*: seq[tuple[name: string, address: uint64]]

  proc beaconFuncAddr*(name: string): uint64 =
    ## Address of an internal Beacon function for the import resolver, or 0.
    for entry in functionTable.mitems:
      if entry.name == name:
        return entry.address
    0

  functionTable = @[
    ("BeaconDataParse", cast[uint64](BeaconDataParse)),
    ("BeaconDataInt", cast[uint64](BeaconDataInt)),
    ("BeaconDataShort", cast[uint64](BeaconDataShort)),
    ("BeaconDataLength", cast[uint64](BeaconDataLength)),
    ("BeaconDataExtract", cast[uint64](BeaconDataExtract)),
    ("BeaconFormatAlloc", cast[uint64](BeaconFormatAlloc)),
    ("BeaconFormatReset", cast[uint64](BeaconFormatReset)),
    ("BeaconFormatFree", cast[uint64](BeaconFormatFree)),
    ("BeaconFormatAppend", cast[uint64](BeaconFormatAppend)),
    ("BeaconFormatPrintf", cast[uint64](BeaconFormatPrintf)),
    ("BeaconFormatToString", cast[uint64](BeaconFormatToString)),
    ("BeaconFormatInt", cast[uint64](BeaconFormatInt)),
    ("BeaconPrintf", cast[uint64](BeaconPrintf)),
    ("BeaconOutput", cast[uint64](BeaconOutput)),
    ("BeaconUseToken", cast[uint64](BeaconUseToken)),
    ("BeaconRevertToken", cast[uint64](BeaconRevertToken)),
    ("BeaconIsAdmin", cast[uint64](BeaconIsAdmin)),
    ("BeaconGetSpawnTo", cast[uint64](BeaconGetSpawnTo)),
    ("BeaconSpawnTemporaryProcess", cast[uint64](BeaconSpawnTemporaryProcess)),
    ("BeaconInjectProcess", cast[uint64](BeaconInjectProcess)),
    ("BeaconInjectTemporaryProcess", cast[uint64](BeaconInjectTemporaryProcess)),
    ("BeaconCleanupProcess", cast[uint64](BeaconCleanupProcess)),
    ("toWideChar", cast[uint64](toWideChar)),
  ]
