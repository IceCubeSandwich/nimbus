## Network resilience helpers: exponential backoff, retry, server failover.
import asyncdispatch
import algorithm
import options
import random
import config

proc randomJitter(maxMs: int): int =
  if maxMs <= 0: return 0
  rand(0 .. maxMs)

proc backoffDelay*(attempt: int, cfg: Config): int =
  ## Exponential backoff: delay doubles per attempt, plus jitter.
  let base = cfg.RetryDelayMs * (1 shl attempt)
  let capped = min(base, cfg.RetryDelayMs * 8)
  result = capped + randomJitter(cfg.RetryJitterMs)

proc rotateServers*(cfg: Config) =
  ## Order the server list so the least-used server is tried first.
  ## Servers with Count == 0 are fresh; they are tried before
  ## reusing high-count ones.
  cfg.Servers.sort(serverCmp)

proc withTimeoutMs*[T](fut: Future[T], timeoutMs: int): Future[Option[T]] {.async.} =
  ## Race a future against a timeout. Returns none(T) on timeout.
  ## (Named withTimeoutMs to avoid clashing with asyncdispatch.withTimeout.)
  if await fut.withTimeout(timeoutMs):
    return some(fut.read())
  else:
    return none(T)
