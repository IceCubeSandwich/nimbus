+++
title = "drives"
chapter = false
weight = 105
hidden = false
+++

## Summary
List drives on the target — works on both Windows and Linux.
 
- Needs Admin: False  
- Version: 1  
- Author: @0xtb  

### Arguments

None.

## Usage

```
drives
```

## MITRE ATT&CK Mapping

- T1135  

## Detailed Summary

On Windows this calls `GetLogicalDriveStringsW` to enumerate logical drive
letters. On Linux it lists paths matching `/dev/sd*[a-z]`.
