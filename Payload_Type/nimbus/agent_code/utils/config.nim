from random import randomize, rand
from strutils import parseInt, parseBool

proc parseIntOr(s: string, fallback: int): int =
    ## Fall back when a placeholder survives substitution (e.g. the C2
    ## profile lacks the key) instead of crashing config creation
    try: parseInt(s)
    except CatchableError: fallback

type
    Server* = object 
       Domain*: string
       Count*: int

type
    Config* = ref object
       CallBackHosts*: seq[string]
       Servers*: seq[Server]
       PayloadUUID*: string
       UUID*: string
       UserAgent*: string
       HostHeader*: string
       Sleep*: int
       Jitter*: int
       KillDate*: string
       Param*: string
       ChunkSize*: int
       DefaultProxy*: bool
       ProxyAddress*: string
       ProxyUser*: string
       ProxyPassword*: string
       GetUrl*: string
       PostUrl*: string
       Psk*: string
       TimeoutMs*: int        # per-request timeout (default: 30000)
       MaxRetries*: int       # retry attempts per server (default: 2)
       RetryDelayMs*: int     # initial backoff in milliseconds (default: 1000)
       RetryJitterMs*: int    # max random jitter added to backoff (default: 500)

proc `$`*(c: Config): string =
    ## Stringify a Config ref (debug output).
    if c.isNil: "Config(nil)" else: $(c[])

proc createConfig*() : Config =
    # Compile-time PSK: the builder passes -d:AESPSK=<base64 key> for
    # aes256_hmac builds. {.strdefine.} is required — a plain const silently
    # ignores the define and leaves the agent with an EMPTY key while the
    # server holds the real one (checkin decrypt fails, no callback).
    const AESPSK {.strdefine.}: string = ""
    var temp = Config(
        CallBackHosts: @["callback_host:callback_port"],
        PayloadUUID: "payload_uuid",
        UserAgent: "USER_AGENT",
        HostHeader: "domain_front",
        Param: "query_path_name",
        ChunkSize: parseInt("512000"),
        DefaultProxy: parseBool("false"),
        ProxyAddress: "proxy_host:proxy_port",
        ProxyUser: "proxy_user",
        ProxyPassword: "proxy_pass",
        Sleep: parseIntOr("callback_interval", 10),
        Jitter: parseIntOr("callback_jitter", 23),
        KillDate: "killdate",
        GetUrl: "/get_uri",
        PostUrl: "/post_uri",
        Psk: AESPSK,
        TimeoutMs: parseInt("30000"),
        MaxRetries: parseInt("2"),
        RetryDelayMs: parseInt("1000"),
        RetryJitterMs: parseInt("500")
    )

    for host in temp.CallBackHosts:
        temp.Servers.add(Server(Domain: host, Count: 0))
    result = temp

proc serverCmp*(x, y: Server): int =
    # custom sorting cmp proc for Server objects
    # don't think i need this for now
    let tone = x.Count
    let ttwo = y.Count
    if tone < ttwo: -1
    elif tone == ttwo: 0
    else: 1

proc genSleepTime*(config: Config): float =
    randomize()
    let temp = config.Jitter / 100
    let sleepTime = float(config.Sleep)
    let slow = float(sleepTime - (sleepTime * temp))
    let shigh = float(sleepTime + (sleepTime * temp))
    let dwell = rand(slow..shigh)
    result = dwell * 1000
