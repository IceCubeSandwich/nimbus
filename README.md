![Nimbus](agent_icons/nimbus.svg)

Nimbus is a cross-platform (Linux & Windows) implant written in Nim as a fun project to learn about Nim and see what it can bring to the table for red team tool development. It is based on [Nimplant](https://github.com/MythicAgents/Nimplant) and developed a little further. Currently, the public part of Nimbus lacks extensive evasive tradecraft; however, this is being left open as a challenge for the reader.


## Installation

You'll need a working [Mythic](https://github.com/its-a-feature/Mythic/) 3.x install. From the unzipped Nimbus folder, run:

`bash install.sh` (or `bash install.sh /path/to/Mythic` if Mythic isn't at `~/Desktop/Mythic`)

The installer removes any previous nimbus/nimpostor service, installs the payload type into Mythic, and restarts the stack. Watch it register with `sudo ./mythic-cli logs nimbus` (expect `[+] All services synced with Mythic!`).

### Highlighted Agent Features
- Cross-platform
- Fully asynchronous
- Can generate agents compiled from both C and C++ source code
- Can generate agent as shellcode
- Execute_Assembly functionality

## Commands Manual Quick Reference

Command | Syntax | Description
------- | ------ | -----------
cat | `cat [file]` | Retrieve the output of a file.
cd | `cd [dir]` | Change working directory.
cp | `cp [source] [destination]` | Copy a file from source to destination. Modal popup.
curl | `curl [url] [method] [headers] [body]` | Execute a single web request.
download | `download [path]` | Download a file off the target system.
drives | `drives` | List drives on the target (Windows and Linux).
execute_assembly | `execute_assembly [file]` | Loads a .NET file into memory and executes it.
execute_bof | `execute_bof [file] [entry] [args]` | Execute an x64 Windows BOF (COFF) in memory with Beacon-compatible argument packing and output capture.
exit | `exit` | Exit a callback.
getav | `getav` | Get installed antivirus programs (Windows only).
getenv | `getenv` | Get all of the current environment variables.
jobs | `jobs` | List all running jobs.
kill | `kill [pid]` | Attempt to kill the process specified by `[pid]`.
ls | `ls [path]` | List files and folders in `[path]`. Defaults to current working directory.
mkdir | `mkdir [dir]` | Create a directory.
mv | `mv [source] [destination]` | Move a file from source to destination. Modal popup.
ps | `ps` | List process information.
pwd | `pwd` | Print working directory.
rm | `rm [path]` | Remove a file specified by `[path]`
setenv | `setenv [envname] [value]` | Sets an environment variable to your choosing.
shell | `shell [command]` | Run a shell command, spawned as `cmd.exe /c [command]` on Windows or `sh -c [command]` on Linux.
sleep | `sleep [seconds] [jitter]` | Set the callback interval (seconds) and optionally the jitter percentage.
unsetenv | `unsetenv [envname]` | Unset an environment variable.
upload | `upload` | Upload a file to a remote path on the machine. Modal popup.

### BOF wrappers

145 typed wrapper commands are available as the separate **Nimbus Armory** package (released together with this core at 0.1.0-rc1), one per bundled BOF from trustedsec/cs-situational-awareness-bof (72), trustedsec/CS-Remote-OPs-BOF (52) and Tw1sm/SQL-BOF (21). Each wrapper packs its arguments server-side with Cobalt Strike bof_pack semantics and dispatches through `execute_bof`. The agent's dispatch tables already list the Armory command names; without the Armory modules installed those entries are inert, and the core package is fully functional without them. All wrappers are Windows x64 only.

> Note: C2-Tool-Collection and Kerbeus-BOF wrappers/assets were removed during the release-readiness licensing review because no redistribution license could be established for those upstream projects. See `THIRD_PARTY_NOTICES.md`.

## Supported C2 Profiles

Currently, only one C2 profile is available to use when creating a new Nimbus agent: HTTP.

### HTTP Profile

The HTTP profile calls back to the Mythic server over the basic, non-dynamic profile. All profile parameters are respected and stamped into Nimbus at compile time, including the GET/POST URIs, query parameter name, headers (User-Agent / Host), callback interval and jitter, killdate, and AESPSK encryption.

Note: the agent does not implement TLS — `callback_host` must use the `http://` scheme (the builder rejects `https://` hosts).

</br>

*More coming soon!*

### Roadmap
- [x] Implement functionality to execute BOFs
- [ ] Integration of a socks proxy
- [ ] P2P communication between agents
- [ ] Remote process injection capabilities

## Repository structure

```
Payload_Type/nimbus/    agent source, BOF runtime, Mythic service
                      (BOF objects and typed wrappers ship in the Nimbus Armory package)
documentation-payload/  Mythic documentation bundle (one page per command)
tests/                  repository assurance gate (tests/repository_checks.sh)
.github/workflows/      CI assurance checks
```

Full layout and ownership notes: MAINTAINERS.md.

## Platforms and dependencies

- **Supported agent platforms:** Windows x64 and Linux (the pre-existing agent commands). The `execute_bof` command and all BOF wrappers are **Windows x64 only**; other platforms return a clean "Windows only" error.
- **Not supported:** 32-bit Windows agents for BOF execution (COFF is x64-only); full Linux build of the agent is currently broken upstream of this fork (see Known limitations).
- **Build deps:** Nim (MIT), mingw-w64 (Windows cross), Python 3 + mythic-container 0.6.16; full list and licenses in DEPENDENCIES.md.

## Release status

**0.1.0-rc1 (release candidate).** Implemented and statically inspected; the agent cross-compiles for Windows with zero errors. **No independent runtime validation on Windows has been performed yet** — see VALIDATION_REPORT.md for the per-component evidence matrix. The stable designation is withheld until the runtime validation gate in RELEASE_CHECKLIST.md is passed.

## Known limitations

- BOF execution and wrapper commands are implemented but not runtime-verified (compilation and unit tests only).
- The full agent does not build on Linux (pre-existing `winim/clr`, `winim/com` usage; confirmed against the pristine upstream snapshot).
- Upstream snapshot commit IDs for the Armory's bundled BOFs were not recorded at fetch time (branch + date recorded instead).
- The Armory's bundled third-party BOFs are unmodified upstream code compiled from public sources; their OPSEC properties are the upstream projects' responsibility.

## Third-party attribution

The BOF runtime design follows NiCOFF (MIT, Furkan Göksel). The Armory package's bundled BOFs are GPLv2 works of TrustedSec and Tw1sm; see the Armory package's THIRD_PARTY_NOTICES.md for its obligations. Full notices for this package: THIRD_PARTY_NOTICES.md. Machine-readable inventory: sbom.json.

## Authorized use

This is offensive-security tooling. Use it only on systems you own or are explicitly authorized to test. See SECURITY.md for the responsible-use statement, risks, and the vulnerability reporting channel.

## Documentation

- Command reference: documentation-payload/nimbus/commands/
- Validation status: VALIDATION_REPORT.md
- Release process: RELEASE_CHECKLIST.md, RELEASE_NOTES.md
- Contributing: CONTRIBUTING.md, CODE_OF_CONDUCT.md
