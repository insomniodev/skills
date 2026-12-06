# Programs and services

## main

`main` parses nothing and decides nothing. It calls one function with everything that function
would otherwise take from globals, and turns the result into an exit status:

```go
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	err := run(ctx, os.Args[1:], os.Stdin, os.Stdout, os.Stderr)
	stop()
	if err != nil {
		fmt.Fprintln(os.Stderr, "name:", err)
		os.Exit(1)
	}
}
```

- `run` holds the deferred cleanup, so it has finished before `os.Exit`. Tests call `run` with
  their own arguments and buffers.
- Parse flags on `flag.NewFlagSet(name, flag.ContinueOnError)` with its output set to the
  stderr writer. Map a parse error to exit status 2 and `flag.ErrHelp` to 0.
- When several exit statuses matter, return a status from `run` or an error type that
  carries one.

## Streams

- Results go to standard output, and diagnostics, progress and logs go to standard error, so
  the output can be piped.
- Wrap standard output in a `bufio.Writer` for more than a few lines, and check the error from
  `Flush` before returning success. A full disk or a closed pipe shows up there and nowhere
  else.
- `bufio.Scanner` stops with `bufio.ErrTooLong` on a line over 64 KiB. Give it a larger buffer
  with `Buffer`, or read with `bufio.Reader.ReadBytes('\n')`, when input lines are not bounded.
  Check `scanner.Err()` after the loop either way.
- Treat input as bytes unless the format says it is text. A conversion through `string` and
  `[]rune` replaces invalid UTF-8.
- Decide what a missing final newline, a `\r\n` ending and an empty input mean, and test each.

## Files and directories

- Writing a file that something else depends on:

  ```go
  func writeFile(path string, write func(io.Writer) error) (err error) {
      f, err := os.CreateTemp(filepath.Dir(path), filepath.Base(path)+".tmp*")
      if err != nil {
          return err
      }
      defer func() {
          if err != nil {
              f.Close()
              os.Remove(f.Name())
          }
      }()
      if err = write(f); err != nil {
          return err
      }
      if err = f.Sync(); err != nil {
          return err
      }
      if err = f.Close(); err != nil {
          return err
      }
      return os.Rename(f.Name(), path)
  }
  ```

  The rename replaces the old file in one step, so a reader sees the old content or the new
  and a crash leaves no half-written file. `os.CreateTemp` creates the file with mode 0600:
  call `f.Chmod` when others must read it.
- Take per-user locations from `os.UserConfigDir`, `os.UserCacheDir` and `os.UserHomeDir`,
  not from a hard-coded `~/.config`. Create a directory where the write happens, not in the
  function that computes the path.
- A missing config or state file on first run is the default state, not an error:
  `errors.Is(err, fs.ErrNotExist)`.
- Two processes or goroutines that read, modify and write the same file need a lock, or one
  owner that does all the writing.
- A path built from untrusted input is opened through `os.Root`, which refuses to leave its
  directory.

## Logging

Use `log/slog` for new structured logging, with the handler chosen in `main` and the
`*slog.Logger` passed to what needs it. A package that only sometimes logs accepts a nil
logger or defaults to one that discards. A full-screen program logs to a file.

## HTTP clients

- `http.DefaultClient`, `http.Get` and `http.Post` have no timeout, so a server that stops
  answering blocks the caller forever. Create an `http.Client` with a `Timeout`, reuse it, and
  let callers supply their own. When a nil client is accepted, fall back to one with a
  timeout.
- Build each request with `http.NewRequestWithContext`, so the caller's cancellation and
  deadline reach the network.
- Build URLs with `net/url`: `u.JoinPath("items", id)` for path segments and `url.Values`
  for the query. Formatting user data into a URL string leaves it unescaped.
- Close the response body on every path, with `defer resp.Body.Close()` directly after the
  error check. Read it to the end when the connection should be reused.
- Check `resp.StatusCode` before decoding. For a failure, return an error that carries the
  status and a bounded part of the body, `io.LimitReader(resp.Body, 4<<10)`, and map the
  statuses callers act on to sentinel errors they can match.
- Retry only what is safe to repeat, with backoff, a limit and the context.

## HTTP servers

- Construct an `http.Server` and set at least `ReadHeaderTimeout`. The package-level
  `http.ListenAndServe` has no timeouts and cannot be shut down.
- Patterns on `http.ServeMux` take a method and wildcards, `"GET /items/{id}"`, read with
  `r.PathValue("id")`.
- Use `r.Context()` for the work a request starts, so it stops when the client goes away.
- Bound request bodies with `http.MaxBytesReader`.

### Shutdown

```go
srv := &http.Server{Addr: addr, Handler: mux, ReadHeaderTimeout: 10 * time.Second}
errc := make(chan error, 1)
go func() { errc <- srv.ListenAndServe() }()

select {
case err := <-errc:
	return err // failed to start, or stopped on its own
case <-ctx.Done():
}
shutdownCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), 10*time.Second)
defer cancel()
if err := srv.Shutdown(shutdownCtx); err != nil {
	return fmt.Errorf("shutdown: %w", err)
}
// stop background workers, then save state, returning any error
```

- `Shutdown` stops accepting, waits for requests in flight and returns. `Close` drops them.
- `ListenAndServe` returns `http.ErrServerClosed` after `Shutdown`. That is the normal end,
  not a failure to report.
- The order is: stop taking work, let work in flight finish, stop background goroutines,
  write state, exit. A failure in a late step still sets a non-zero exit status.
- Handle the signal with `signal.NotifyContext`, or `signal.Notify` on a channel with a buffer
  of one. A second signal should end the wait.
- Verify with the real binary: send the signal while a slow request is in flight, and check
  the response, the exit status and what was written.
