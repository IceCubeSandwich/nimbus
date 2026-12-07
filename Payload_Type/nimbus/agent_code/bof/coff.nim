## Manual parser and relocation engine for x64 Windows COFF (BOF) object
## files. Ported from NiCOFF (frkngksl) with the fixes required by the PRD:
##  - bounds-checked on every file and memory access (NFR-3 fuzz safety)
##  - internal symbols resolve against their OWN section, not forced to .text
##  - IMAGE_REL_AMD64_ADDR32 (2) and ADDR32NB (3) implemented; unsupported
##    relocation types raise an error naming the type and section (FR-3)
##  - external references counted across ALL sections, not just .text
##
## This module is deliberately free of winim/Windows imports so the parser
## and relocation math can be unit tested on any platform.
import strutils

type
  BofError* = object of ValueError

const
  IMAGE_FILE_MACHINE_AMD64* = 0x8664'u16
  IMAGE_SYM_CLASS_EXTERNAL* = 0x02'u8

  # AMD64 relocation types (winnt.h). Note: ADDR32NB is type 0x0003 per the
  # COFF spec; the PRD's "(7)" is a typo (0x0007 is REL32_3).
  IMAGE_REL_AMD64_ABSOLUTE* = 0x0000'u16
  IMAGE_REL_AMD64_ADDR64*   = 0x0001'u16
  IMAGE_REL_AMD64_ADDR32*   = 0x0002'u16
  IMAGE_REL_AMD64_ADDR32NB* = 0x0003'u16
  IMAGE_REL_AMD64_REL32*    = 0x0004'u16

  SectionAlign* = 16  # runtime alignment of mapped sections (SSE-safe)

type
  CoffSection* = object
    name*: string
    rawOffset*: int        # file offset of section raw data
    rawSize*: int          # SizeOfRawData in file
    virtSize*: int         # VirtualSize field (0 for most COFF)
    relocOffset*: int      # file offset of relocation entries
    numRelocations*: int
    runtimeOffset*: int    # offset inside the mapped image
    runtimeSize*: int      # bytes mapped (rawSize, or virtSize for .bss)
    isText*: bool

  CoffSymbol* = object
    name*: string
    value*: uint32
    sectionNumber*: int    # signed; 0 = external/undefined
    storageClass*: uint8

  Reloc* = object
    virtualAddress*: uint32
    symbolIndex*: uint32
    rtype*: uint16

  CoffImage* = object
    data*: seq[byte]             # the raw .o bytes
    sections*: seq[CoffSection]
    symbols*: seq[CoffSymbol]
    stringTableOffset*: int      # file offset of COFF string table

const
  FileHeaderSize = 20
  SectionHeaderSize = 40
  SymbolEntrySize = 18
  RelocEntrySize = 10
  MaxSections = 96
  MaxSymbols = 65535

proc check(cond: bool, msg: string) =
  if not cond:
    raise newException(BofError, msg)

proc u16le(data: seq[byte], off: int): uint16 =
  cast[ptr uint16](unsafeAddr data[off])[]

proc u32le(data: seq[byte], off: int): uint32 =
  cast[ptr uint32](unsafeAddr data[off])[]

proc alignUp(v, align: int): int =
  ## Round up to the next multiple of align (align must be a power of two).
  (v + align - 1) and not (align - 1)

proc shift(p: ptr byte, off: int): ptr byte =
  cast[ptr byte](cast[ByteAddress](p) + off)

proc sectionRuntimeSize(rawSize, virtSize: int): int =
  if rawSize != 0:
    rawSize
  else:
    virtSize

proc readSymbolName(img: CoffImage, off: int): string =
  ## Symbol name: either 8 inline bytes or an offset into the string table.
  check(off + 8 <= img.data.len, "symbol name outside file bounds")
  let firstWord = cast[uint32](u32le(img.data, off))
  if firstWord == 0:
    let nameOffset = cast[int](u32le(img.data, off + 4))
    if nameOffset == 0:
      return ""  # empty name (padding/file symbols), legal per spec
    let start = img.stringTableOffset + nameOffset
    check(start < img.data.len,
      "symbol string table offset out of bounds: " & $nameOffset)
    var finish = start
    while finish < img.data.len and img.data[finish] != 0'u8:
      inc finish
    check(finish < img.data.len, "unterminated string table entry")
    result = cast[string](img.data[start ..< finish])
  else:
    var raw = cast[string](img.data[off ..< off + 8])
    let nul = find(raw, '\0')
    if nul >= 0:
      raw = raw[0 ..< nul]
    result = raw

proc parseCoff*(data: openArray[byte]): CoffImage =
  ## Parse a COFF object file fully. Raises BofError on anything malformed.
  result.data = @data
  let size = result.data.len
  check(size >= FileHeaderSize, "file too small for a COFF header")

  let machine = u16le(result.data, 0)
  check(machine == IMAGE_FILE_MACHINE_AMD64,
    "not an AMD64 COFF file (machine 0x" & toHex(machine) & "); only x64 BOFs are supported")

  let numSections = cast[int](u16le(result.data, 2))
  let symTableOff = cast[int](u32le(result.data, 8))
  let numSymbols = cast[int](u32le(result.data, 12))
  let optHeaderSize = cast[int](u16le(result.data, 16))
  check(numSections > 0 and numSections <= MaxSections,
    "unreasonable section count: " & $numSections)
  check(numSymbols <= MaxSymbols, "unreasonable symbol count: " & $numSymbols)

  # Section header array follows the file header + optional header
  let secHeadersOff = FileHeaderSize + optHeaderSize
  check(secHeadersOff + numSections * SectionHeaderSize <= size,
    "section headers extend past end of file")

  var totalMapped = 0
  for i in 0 ..< numSections:
    let off = secHeadersOff + i * SectionHeaderSize
    var sec: CoffSection
    var nameBytes = cast[string](result.data[off ..< off + 8])
    let nul = find(nameBytes, '\0')
    if nul >= 0:
      nameBytes.setLen(nul)
    sec.name = nameBytes
    sec.virtSize = cast[int](u32le(result.data, off + 8))
    sec.rawSize = cast[int](u32le(result.data, off + 16))
    sec.rawOffset = cast[int](u32le(result.data, off + 20))
    sec.relocOffset = cast[int](u32le(result.data, off + 24))
    sec.numRelocations = cast[int](u16le(result.data, off + 32))
    check(sec.rawOffset + sec.rawSize <= size,
      "section " & sec.name & " raw data extends past end of file")
    check(sec.relocOffset + sec.numRelocations * RelocEntrySize <= size,
      "relocation table of section " & sec.name & " extends past end of file")
    sec.isText = sec.name == ".text"
    sec.runtimeSize = sectionRuntimeSize(sec.rawSize, sec.virtSize)
    sec.runtimeOffset = alignUp(totalMapped, SectionAlign)
    totalMapped = sec.runtimeOffset + sec.runtimeSize
    result.sections.add(sec)

  # Symbol table and string table
  let symTableEnd = symTableOff + numSymbols * SymbolEntrySize
  check(symTableOff > 0 and symTableEnd <= size,
    "symbol table extends past end of file")
  result.stringTableOffset = symTableEnd
  check(symTableEnd + 4 <= size, "no COFF string table")
  let stringTableSize = cast[int](u32le(result.data, symTableEnd))
  check(stringTableSize >= 4 and symTableEnd + stringTableSize <= size,
    "string table extends past end of file")

  for i in 0 ..< numSymbols:
    let off = symTableOff + i * SymbolEntrySize
    var sym: CoffSymbol
    sym.name = readSymbolName(result, off)
    sym.value = u32le(result.data, off + 8)
    sym.sectionNumber = cast[int](cast[int16](u16le(result.data, off + 12)))
    sym.storageClass = result.data[off + 16]
    result.symbols.add(sym)

proc symbolAt*(img: CoffImage, index: uint32): CoffSymbol =
  check(index.int < img.symbols.len,
    "relocation symbol index out of bounds: " & $index)
  img.symbols[index]

proc relocations*(img: CoffImage, secIndex: int): seq[Reloc] =
  check(secIndex >= 0 and secIndex < img.sections.len,
    "section index out of bounds")
  let sec = img.sections[secIndex]
  for i in 0 ..< sec.numRelocations:
    let off = sec.relocOffset + i * RelocEntrySize
    result.add Reloc(
      virtualAddress: u32le(img.data, off),
      symbolIndex: u32le(img.data, off + 4),
      rtype: u16le(img.data, off + 8))

proc isExternalRef(sym: CoffSymbol): bool =
  sym.storageClass == IMAGE_SYM_CLASS_EXTERNAL and sym.sectionNumber == 0

proc countExternalRefs*(img: CoffImage): int =
  ## One pointer slot is reserved per external relocation reference, across
  ## ALL sections (NiCOFF only counted .text, which under-allocated).
  for secIndex in 0 ..< img.sections.len:
    for rel in img.relocations(secIndex):
      if isExternalRef(symbolAt(img, rel.symbolIndex)):
        inc result

proc mappedSize*(img: CoffImage): int =
  ## Total bytes to allocate: aligned sections plus one 8-byte slot per
  ## external reference.
  var total = 0
  for sec in img.sections:
    total = alignUp(total, SectionAlign) + sec.runtimeSize
  result = total + countExternalRefs(img) * 8

proc findEntry*(img: CoffImage, entryName: string): int =
  ## Returns the runtime-image offset of the entry symbol, or -1.
  for sym in img.symbols:
    if sym.name == entryName and sym.sectionNumber > 0 and
       sym.sectionNumber <= img.sections.len:
      return img.sections[sym.sectionNumber - 1].runtimeOffset + cast[int](sym.value)
  -1

proc entryCandidates*(img: CoffImage): seq[string] =
  ## Symbols that could serve as an entry (for error messages, FR-4).
  for sym in img.symbols:
    if sym.sectionNumber > 0 and sym.sectionNumber <= img.sections.len and
       sym.name.len > 0 and sym.storageClass == IMAGE_SYM_CLASS_EXTERNAL:
      result.add(sym.name)

proc writeU32(mem: ptr byte, memSize: int, patchOffset: int, value: uint32) =
  check(patchOffset + 4 <= memSize, "relocation write out of bounds")
  cast[ptr uint32](shift(mem, patchOffset))[] = value

proc readU32(mem: ptr byte, memSize: int, patchOffset: int): uint32 =
  check(patchOffset + 4 <= memSize, "relocation read out of bounds")
  cast[ptr uint32](shift(mem, patchOffset))[]

proc readU64(mem: ptr byte, memSize: int, patchOffset: int): uint64 =
  check(patchOffset + 8 <= memSize, "relocation read out of bounds")
  cast[ptr uint64](shift(mem, patchOffset))[]

proc applyRelocations*(
    img: CoffImage,
    base: uint64,
    mem: ptr byte,
    memSize: int,
    resolveExternal: proc(name: string): uint64) =
  ## Apply every relocation in the mapped image at `base`. `mem`/`memSize`
  ## describe the mapped memory (sections + external pointer slots).
  ## `resolveExternal` maps a symbol name (with __imp_ stripped) to an
  ## absolute address, returning 0 when unknown (FR-4 clear error).
  var externalSlotIndex = 0
  let sectionsEnd = mappedSize(img) - countExternalRefs(img) * 8

  for secIndex in 0 ..< img.sections.len:
    let sec = img.sections[secIndex]
    for rel in img.relocations(secIndex):
      check(sec.runtimeSize == 0 or cast[int](rel.virtualAddress) < sec.runtimeSize,
        "relocation virtual address outside section " & sec.name)
      # patch offset inside the mapped image
      let patchOffset = sec.runtimeOffset + cast[int](rel.virtualAddress)
      check(patchOffset < memSize, "relocation patch offset out of bounds")
      let patchAddress = base + cast[uint64](patchOffset)
      let sym = symbolAt(img, rel.symbolIndex)

      if isExternalRef(sym):
        let funcAddr = resolveExternal(sym.name)
        check(funcAddr != 0, "unresolved external symbol: " & sym.name)
        let slotOffset = sectionsEnd + externalSlotIndex * 8
        check(slotOffset + 8 <= memSize, "external slot out of bounds")
        cast[ptr uint64](shift(mem, slotOffset))[] = funcAddr
        let slotAddress = base + cast[uint64](slotOffset)
        let delta = cast[uint32](slotAddress - patchAddress - 4)
        writeU32(mem, memSize, patchOffset,
                 readU32(mem, memSize, patchOffset) + delta)
        inc externalSlotIndex
        continue

      # Internal/static symbol: apply within the symbol's OWN section.
      let targetSecIndex = sym.sectionNumber - 1
      check(targetSecIndex >= 0 and targetSecIndex < img.sections.len,
        "symbol '" & sym.name & "' has invalid section number " &
        $sym.sectionNumber)
      let sectionStart = base + cast[uint64](img.sections[targetSecIndex].runtimeOffset)

      case rel.rtype
      of IMAGE_REL_AMD64_ABSOLUTE:
        discard  # no-op
      of IMAGE_REL_AMD64_REL32:
        writeU32(mem, memSize, patchOffset,
          readU32(mem, memSize, patchOffset) +
          cast[uint32](sectionStart + cast[uint64](sym.value) - patchAddress - 4))
      of IMAGE_REL_AMD64_ADDR32NB:
        # 32-bit address relative to the image base (no image base added)
        writeU32(mem, memSize, patchOffset,
          readU32(mem, memSize, patchOffset) +
          cast[uint32](sectionStart - base + cast[uint64](sym.value)))
      of IMAGE_REL_AMD64_ADDR64:
        check(patchOffset + 8 <= memSize, "relocation write out of bounds")
        cast[ptr uint64](shift(mem, patchOffset))[] =
          readU64(mem, memSize, patchOffset) + sectionStart + cast[uint64](sym.value)
      of IMAGE_REL_AMD64_ADDR32:
        writeU32(mem, memSize, patchOffset,
          readU32(mem, memSize, patchOffset) +
          cast[uint32](sectionStart + cast[uint64](sym.value)))
      else:
        raise newException(BofError,
          "unsupported relocation type 0x" & toHex(rel.rtype) &
          " in section " & sec.name)
