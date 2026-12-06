---
name: terminal-apps
description: Build, test and drive command-line and terminal UI programs, including prompts, REPLs, full-screen TUIs and long-lived shell or SSH sessions, by running them in a real terminal through tmux with the bundled scripts/tui. Use when a change or check depends on how a program behaves at a terminal rather than in a pipe.
---

# Terminal apps

Start with what needs verifying, then pick the cheapest method that observes it. Most of a
command-line program's behaviour is visible from a plain shell. Its terminal behaviour, such as
prompts, colour, redraws, key handling and resizing, needs a real terminal. You have no terminal
of your own: `scripts/tui` in this skill's directory provides one by running the program in a
detached tmux session that you type into and read. Call it by its full path.

## Choose the method

| To verify | Use | Because |
| --- | --- | --- |
| Output, exit status, files written, behaviour on bad input | Plain shell and the project's tests | Exact stdout, stderr and status with no screen-scraping |
| A TUI's state changes and rendering | The framework's test harness, see [TUI test harnesses](references/harnesses.md) | Fast, deterministic, runs in CI |
| The real binary at a terminal: prompts, Ctrl+C, TTY detection, colour, resize, full-screen flows | `scripts/tui` | The only method that gives the program a real terminal |
| A session that must keep its state between commands, such as SSH, a REPL or a debugger | `scripts/tui` with `run`, `keys` and `snap` | The process outlives each of your shell calls |

Cover behaviour with harness or shell tests where you can, and keep `scripts/tui` for the last
end-to-end pass and for what only a terminal shows. A program can behave differently when its
output is a pipe, so when TTY behaviour matters, check both.

## Driving a program

`tui help` lists every command and its options. A session follows one loop: start at a fixed
size, wait for a known screen, act, wait, read.

```sh
tui=/path/to/terminal-apps/scripts/tui
$tui start demo -s 100x30 -c ./project -- ./target/debug/app
$tui wait demo --text 'Ready'        # never sleep: wait on what the screen shows
$tui keys demo j j Enter
$tui wait demo                       # until the screen stops changing
$tui snap demo                       # read the result
$tui stop demo
```

- Wait on a condition after every action. `--text` and `--gone` wait for something to appear
  or disappear, `--stable` for a redraw to finish, `--exit` for the program to end. A sleep
  makes the check slow when it is long and flaky when it is short.
- Prefer `--text` with a pattern that only the expected screen contains. `--stable` alone can
  pass between two phases of a slow redraw, such as before data arrives.
- Use `keys` for named keys and single characters, and `type` for text to enter verbatim. After
  `Escape`, wait before the next key: many programs read Escape followed quickly by another key
  as an Alt combination.
- For a shell or SSH session, `run` types a command, waits for it and exits with its status.
  It needs a POSIX shell (bash, zsh, sh) at the prompt. On a timeout the command is still
  running: send `C-c` before reusing the session.
- After the program exits, the session keeps its last screen. `info` reports the exit status.
- Use `snap --ansi` when colour or style is part of the check, and compare snapshots at the
  same size. Check small and unusual sizes with `resize`.

## Safety

- `scripts/tui` runs its own tmux server (socket `agent-tui`) without the user's config. Never
  send keys to the user's own tmux sessions or panes unless they ask you to, and then confirm
  the target with `tmux list-panes -a` first: keys land wherever the target points.
- Name each session for its task and `stop` it when the check ends, or `stop --all` when
  finishing. A forgotten session keeps its program running.
- Treat scrollback as sensitive. Anything typed or printed, including tokens and passwords,
  stays readable through `snap --history` until the session stops. Do not type secrets
  through `keys` or `type`. Let the user enter them in the session.
- To let the user watch, give them the command `watch` prints. It attaches read-only.

## Reporting

State which method verified each behaviour and at what terminal size. Quote the relevant part
of a snapshot when it shows the result. Name what was checked only through a harness or a pipe
and not at a real terminal.

## References

- For Bubble Tea, Textual and Ratatui test harnesses, see [TUI test harnesses](references/harnesses.md).
