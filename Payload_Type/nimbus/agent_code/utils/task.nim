# Moved Job object here to avoid a circular dependency
import net 

type
    Job* = ref object
       JobId*: int
       TaskId*: string
       Completed*: bool
       Success*: bool
       JobStarted*: bool
       Command*: string
       Parameters*: string
       Response*: string
       Upload*: bool
       Download*: bool
       ExeAsm*: bool
       Bof*: bool
       Screenshot*: bool
       ScreenshotContents*: string
       ChunkingStarted*: bool
       TotalChunks*: int
       ChunkNum*: int
       WriteNum*: int
       FileId*: string
       FileSize*: int64
       Path*: string
       Chunks*: seq[string]

proc `$`*(j: Job): string =
    ## Stringify a Job ref (used by debug output and seq[Job] interpolation).
    if j.isNil: "Job(nil)" else: $(j[])

type
    Task* = object
       action*: string
       id*: string
       parameters*: string
       timestamp*: float

type
    SocksMsg* = ref object
       ServerId*: int
       Data*: string
       Exit*: bool

type
    AddrSpec* = object
       FQDN*: string
       IP*: IpAddress
       Port*: int

proc taskCmp*(x, y: Task): int =
    # custom sorting cmp proc for Task objects
    # don't think i need this for now
    let tone = x.timestamp
    let ttwo = y.timestamp
    if tone < ttwo: -1
    elif tone == ttwo: 0
    else: 1
