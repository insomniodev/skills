# Command-line tools

Start with what an invoking script can conclude from the exit status, stdout, stderr and any
changes already made. Use those promises to decide how a subcommand handles a failed read,
a closed pipe or incomplete work.

## Completion and closed pipes

| Command promise | If stdout closes early | If part of the input is unreadable |
| --- | --- | --- |
| Stream a best-effort listing | A consumer such as `head` may stop the listing successfully if early termination is supported. | A partial listing can succeed if the interface allows omissions and reports them as promised. |
| Verify every input | Keep checking if stdout is optional, or report failure if delivering the report is required. | Signal incomplete coverage. A clean result requires checking every required input. |
| Apply an update to every item | If progress output is optional, stop writing it and finish the updates. If required output fails, follow the command's failure and recovery policy. | Surface incomplete updates and identify what has already taken effect. |

Handle `ErrorKind::BrokenPipe` where the stream and its role are known. Converting an arbitrary
output error into success at the top of `main` can skip outstanding work. Treat a failed final
flush as a write failure when output delivery is required. Keep errors from optional progress
writes separate from operation errors.

## Output and paths

- Keep diagnostics off a stdout stream that consumers parse. Use fallible writes when stream
  errors affect control flow. A diagnostic can be best-effort if its loss still leaves callers
  able to distinguish the outcomes the command promises.
- Preserve the order and framing of the interface. A sorted batch report may need buffering.
  A stream of records can deliver each record and its associated warning as work progresses.
  Define what an empty result or a failure partway through the stream looks like to a consumer.
- Keep filenames as `Path` or `OsStr` while operating on them. `path.display()` is useful for
  human diagnostics and may be lossy. If a machine consumer must reopen the same file, use
  a representation that round-trips every supported filename.

## Testing

Use a process test when the behaviour depends on argument parsing, pipes or exit status.
For a deterministic broken-pipe case, start the child with a pipe whose reader is already
closed. For a mutating command, check the resulting files or records along with the status.
An injected writer is often sufficient for testing write or flush errors inside a function.
