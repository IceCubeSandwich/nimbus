+++
title = "getav"
chapter = false
weight = 100
hidden = false
+++

## Summary

Get the installed antivirus program of the target system. **Windows only** — queries WMI (`root\securitycenter2` → `AntiVirusProduct`).

- Needs Admin: False
- Version: 1
- Author: @0xtb

## Usage

```
getav
```
## Detailed Summary

Enumerates all installed antivirus programs on the system and reports them back to the user.
