## Windows executor for BOFs: maps sections, applies relocations, resolves
## imports and calls the entry symbol. Memory is RW during load and the
## .text region is flipped to RX before execution (FR-2, NFR-2); everything
## stays in memory, nothing touches disk.
when defined(windows):
  import winim/lean
  import strutils
  import coff, beacon

  type
    COFFEntry = proc(args: ptr byte, argSize: uint32) {.stdcall.}

  proc memShift(p: pointer, off: int): pointer =
    cast[pointer](cast[uint](p) + cast[uint](off))

  proc resolveExternalSymbol(symbolName: string): uint64 =
    ## `symbolName` still carries the __imp_ prefix here.
    const impPrefix = "__imp_"
    if not symbolName.startsWith(impPrefix):
      return 0
    let name = symbolName[impPrefix.len .. ^1]

    # Internal Beacon compatibility functions first
    if name.startsWith("Beacon") or name == "toWideChar":
      return beaconFuncAddr(name)

    # Win32 API imports in mingw COFF look like KERNEL32$VirtualAlloc
    # (trustedsec repos, clang) or bare __imp_VirtualAlloc from plain
    # mingw dllimport (C2-Tool-Collection, Kerbeus). Bare names are
    # resolved against already-loaded system DLLs, then by LoadLibrary.
    let dollar = find(name, '$')
    if dollar > 0 and dollar < name.len - 1:
      let libraryName = name[0 ..< dollar]
      let functionName = name[dollar + 1 .. ^1]
      let lib = LoadLibraryA(cstring(libraryName))
      if lib == 0:
        return 0
      return cast[uint64](GetProcAddress(lib, cstring(functionName)))

    # Bare __imp_<function>: search the usual system DLLs.
    const searchDlls = ["kernel32.dll", "advapi32.dll", "user32.dll",
                        "msvcrt.dll", "ntdll.dll", "ole32.dll",
                        "oleaut32.dll", "secur32.dll", "crypt32.dll",
                        "rpcrt4.dll", "shell32.dll", "ws2_32.dll",
                        "samcli.dll", "netapi32.dll", "dnsapi.dll",
                        "bcrypt.dll", "ncrypt.dll", "wldap32.dll",
                        "dbghelp.dll", "psapi.dll", "shlwapi.dll",
                        "gdi32.dll", "winhttp.dll", "wininet.dll",
                        "mpr.dll", "iphlpapi.dll"]
    for dll in searchDlls:
      var lib = GetModuleHandleA(cstring(dll))
      if lib == 0:
        lib = LoadLibraryA(cstring(dll))
      if lib != 0:
        result = cast[uint64](GetProcAddress(lib, cstring(name)))
        if result != 0:
          return result
    result = 0

  proc runBofWindows*(bofData: openArray[byte], entryName: string,
                      args: openArray[byte]): string =
    ## Execute a BOF and return its Beacon output. Raises BofError with a
    ## clear message on any load failure (NFR-3: never crashes the beacon).
    when not defined(amd64):
      raise newException(BofError,
        "BOF execution requires an x64 agent (32-bit is not supported)")
    let img = parseCoff(bofData)
    let totalSize = mappedSize(img)
    let mem = VirtualAlloc(nil, cast[SIZE_T](totalSize),
                           MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE)
    if mem == nil:
      raise newException(BofError, "VirtualAlloc failed for BOF mapping")

    try:
      # Copy raw section bytes; the allocation is zero-filled so .bss
      # (rawSize 0, virtSize N) and section tails start zeroed.
      for sec in img.sections:
        if sec.rawSize > 0:
          copyMem(memShift(mem, sec.runtimeOffset),
                  unsafeAddr bofData[sec.rawOffset], sec.rawSize)

      let base = cast[uint64](mem)
      applyRelocations(img, base, cast[ptr byte](mem), totalSize,
                       resolveExternalSymbol)

      # Lock code down to RX before executing (FR-2)
      for sec in img.sections:
        if sec.isText and sec.runtimeSize > 0:
          var oldProtect: DWORD
          if VirtualProtect(memShift(mem, sec.runtimeOffset),
                            cast[SIZE_T](sec.runtimeSize),
                            PAGE_EXECUTE_READ, addr oldProtect) == 0:
            raise newException(BofError,
              "VirtualProtect(.text -> RX) failed: " & $GetLastError())

      let entryOffset = findEntry(img, entryName)
      if entryOffset < 0:
        raise newException(BofError, "entry symbol '" & entryName &
          "' not found; available: " & entryCandidates(img).join(", "))
      let entry = cast[COFFEntry](memShift(mem, entryOffset))

      var argPtr: ptr byte = nil
      var argLen: uint32 = 0
      if args.len > 0:
        argPtr = cast[ptr byte](unsafeAddr args[0])
        argLen = cast[uint32](args.len)
      entry(argPtr, argLen)

      result = drainBeaconOutput()
    finally:
      discard VirtualFree(mem, 0, MEM_RELEASE)
