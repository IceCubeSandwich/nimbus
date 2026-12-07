+++
title = "mv"
chapter = false
weight = 118
hidden = false
+++

## Summary
Move (rename) a file from source to destination.

- Needs Admin: False  
- Version: 1  
- Author: @0xtb  

### Arguments

#### source

- Description: File to move.  
- Required Value: True  
- Default Value: None  

#### destination

- Description: Destination path.  
- Required Value: True  
- Default Value: None  

## Usage

```
mv [source] [destination]
```

## Detailed Summary

Uses the [moveFile](https://nim-lang.org/docs/os.html#moveFile%2Cstring%2Cstring) proc from Nim's os module.
