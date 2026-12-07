+++
title = "OPSEC"
chapter = false
weight = 10
pre = "<b>1. </b>"
+++

## Considerations

While `nimbus` was not necessarily designed with OPSEC in mind. That does not mean OPSEC is not present and the agent can not be made "stealthier." Future improvements for OPSEC considerations are planned.

### Post-Exploitation Jobs

All post-exploitation jobs ran by `nimbus` are executed within the agent's process memory space. This limits agent exposure to defensive telemetry by reducing interactions with remote processes. This comes with a risk of jobs crashing an agent's process. To combat this risk, `nimbus` is fully asynchronous to minimize the impact of a crashed job to the agent's main executing thread as well as all commands when executed are wrapped inside a try-except block.

### Process Execution

Arbitrary commands can be ran with `nimbus` using the shell command. This is very likely to get caught.
Under the hood this is what happens:

```nim
    when defined(windows):
        let command = "/r" & command
        when not defined(release):
            echo "command: ", command
        result = execProcess("cmd", args=[command], options={poUsePath})
    when defined(linux):
        when not defined(release):
            echo "command: ", command
        result = execProcess("sh", args=["-c", command], options={poUsePath})
```

(The `echo` debug lines only compile into debug builds; release agents print nothing.)
