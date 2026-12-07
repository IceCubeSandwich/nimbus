## Job launcher — entry point for task execution in the beacon loop.
## Dispatches to the command registry (commands.nim) and the
## chunked-transfer handlers (chunking.nim / persistence.nim).
import asyncdispatch
import strutils
import config, task
import commands, persistence, dates, debug

proc jobLauncher*(runningJobs: seq[Job], tasks: seq[Task], curConfig: Config): Future[tuple[jobs: seq[Job], newConfig: Config]] {.async.} =
    # Where the magic happens
    # Iterate through both tasks and running Jobs
    # The only running jobs are Upload and Download for now...
    if checkDate(curConfig.KillDate):
        quit(QuitSuccess)

    var jobSeq: seq[Job]
    var newConfig = curConfig

    for task in tasks:
        debug "Task: ", task
        var jtemp = Job(TaskId: task.id, ChunkNum: 0, Completed: false)
        var temp: string

        try:
            temp = await commands.execute(task, jtemp, newConfig, runningJobs)
            # Chunked jobs that completed inside the handler set Success
            # themselves; failure branches set Completed without Success.
            if not jtemp.Completed:
                jtemp.Success = true
        except CatchableError:
            temp = "An exception has occurred when attempting to do " & task.action.toLower() & " job: with message " & getCurrentExceptionMsg()
            jtemp.Success = false
            jtemp.Completed = true

        jtemp.Response = temp
        # Upload/assembly/BOF jobs stay open until all of their chunks complete
        if not jtemp.Upload and not jtemp.ExeAsm and not jtemp.Bof:
            jtemp.Completed = true
        jobSeq.add(jtemp)

    # Resume previously-running chunked jobs (upload/download/assembly)
    debug "inside joblauncher and runningJobs: ", $(runningJobs)
    for job in runningJobs:
        let copyJob = await resumeJob(job, newConfig)
        jobSeq.add(copyJob)

    result = (jobs: jobSeq, newConfig: newConfig)
