+++
title = "execute_bof"
chapter = false
weight = 100
hidden = false
+++

## Summary

Execute an x64 Windows BOF (COFF object file) in memory with Beacon-compatible argument packing and output capture (FR-1, FR-2, FR-3). Based on NiCOFF by frkngksl, embedded in the agent with hardening fixes: RW then RX section permissions (no RWX), zero-filled .bss, bounds-checked parsing and relocation, int32 datap/formatp fields matching beacon.h, ADDR32/ADDR64/ADDR32NB/REL32 relocations, and external symbol resolution across all sections.

- Needs Admin: False
- Version: 1
- Author: @0xtb

### Arguments

- **file** (File, required with "New File" group): the .o uploaded through Mythic, or
- **filename** (ChooseOne, "Default" group): a .o already registered in Mythic's file store.
- **entry** (String, optional, default `go`): entry symbol to call.
- **args** (String, optional): base64-encoded packed argument blob. Packing follows Cobalt Strike bof_pack semantics (as implemented by `bofpack.py`, byte-compatible with trustedsec's beacon_generate.py): 4-byte little-endian size prefix, then per-field data. Use the typed wrapper commands for bundled BOFs instead of packing by hand.

## Usage

```
execute_bof [file] [entry] [args]
```

## MITRE ATT&CK Mapping

- T1106 (Native API)
- T1620 (Reflective Code Loading)
- T1105 (Ingress Tool Transfer, when a file is uploaded)

## Detailed Summary

The .o is delivered to the agent with the same chunked transfer as `execute_assembly` (FR-13): single-chunk files execute immediately, larger files accumulate chunks across checkins and run once complete. The agent maps the COFF into freshly allocated memory (RW, zero-filled so .bss is valid), copies sections, applies relocations, resolves `__imp_*` imports (Beacon compatibility API provided in-process, Win32 APIs via LoadLibraryA/GetProcAddress, including bare mingw dllimport names), flips .text to RX, and calls the entry point as `void go(char *args, int len)`. BeaconOutput/BeaconPrintf output is captured and returned as the task result.

The BOF byte stream and the packed argument blob never touch disk (NFR-2). BOF load failures raise a descriptive error and never crash the beacon (NFR-3). Non-Windows agents return a clean "Windows only" error (FR-12). The 186 typed wrapper commands (`ipconfig`, `ldapsearch`, `createremotethread`, `krb_asktgt`, ...) rewrite their typed parameters into this command's `{file, entry, args}` shape, so operators normally never call `execute_bof` directly.

A standalone test harness is included at `agent_code/bof/tests/harness.nim` (`harness <file.o> [entry] [hexargs]`) for validating BOFs on a Windows host outside Mythic.
