# Retrieve the contents of a file
import asyncdispatch

proc execute*(path: string): Future[string] {.async.} =
    try:
        result = readFile(path)
    except CatchableError:
        result = "Failed to read file: " & getCurrentExceptionMsg()
