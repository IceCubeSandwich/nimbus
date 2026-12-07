## Resume logic for previously-paused chunked jobs
## (upload / download / execute_assembly).
import asyncdispatch
import config, task, chunking, debug

proc resumeJob*(job: Job, cfg: Config): Future[Job] {.async.} =
  var copyJob = job
  try:
    if job.Download and job.ChunkNum != job.TotalChunks:
      discard await resumeDownload(copyJob, cfg)
    elif job.Upload and not job.Completed:
      discard await resumeUpload(copyJob, cfg)
    elif job.ExeAsm and not job.Completed:
      discard await resumeAssembly(copyJob, cfg)
    elif job.Bof and not job.Completed:
      discard await resumeBof(copyJob, cfg)
  except CatchableError:
    debug "Job resume failed: ", getCurrentExceptionMsg()
  result = copyJob
