+++
title = "kill"
chapter = false
weight = 114
hidden = false
+++

## Summary

Kill a process specified by PID.

- Needs Admin: False
- Version: 1
- Author: @0xtb

### Arguments

## Usage

```
kill [pid]
```

## Detailed Summary

Kill a process, if on Windows uses OpenProcess and TerminateProcess. If on Linux sends a SIGTERM to the PID.

