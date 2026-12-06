# Testing

## Shape

- A table of cases with `t.Run(tc.name, ...)` suits inputs that share a shape. Name each case
  for what it shows. Give a case that needs different setup its own test function.
- Report with the call, what it returned and what was wanted:
  `t.Errorf("Parse(%q) = %v, want %v", in, got, want)`. Use `t.Fatalf` only when the rest of
  the test cannot run. Compare structures with `reflect.DeepEqual`, or
  `github.com/google/go-cmp` where the module already uses it, for a readable diff.
- A helper that can fail takes `t` and calls `t.Helper()` first, so the failure is reported at
  the caller's line.
- `t.TempDir`, `t.Setenv`, `t.Chdir` and `t.Context` set state up and restore it when the
  test ends. `t.Cleanup` does the same for anything else. A cleanup function runs after the
  test function has returned.
- Put tests of exported behaviour in package `x_test`, which sees what a caller sees. Use the
  package itself to reach an unexported function that is worth testing directly.
- `t.Parallel()` is a per-repository habit. Where it is used, a test that sets environment
  variables or the working directory cannot be parallel.
- Add a test function per behaviour. Extending a neighbouring test's table is right when the
  new case has the table's shape.

## What to cover

Cover the edges the code can reach: empty and single-element input, the boundary of every
limit, each documented error, the zero value, input without a trailing newline, non-ASCII and
invalid UTF-8 where bytes pass through. For anything that holds state, cover the sequences:
use before setup, use after close, the same call twice.

## Time

With Go 1.25 or later, `testing/synctest` gives code that sleeps, times out or ticks a fake
clock:

```go
func TestStopsWaitingWhenCancelled(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		start := time.Now()
		done := make(chan error, 1)
		go func() { done <- Do(ctx, policy, alwaysFail) }()

		synctest.Wait() // every goroutine in the bubble is now blocked: Do is in its backoff
		cancel()
		err := <-done

		if !errors.Is(err, context.Canceled) {
			t.Errorf("Do = %v, want context.Canceled", err)
		}
		if waited := time.Since(start); waited != 0 {
			t.Errorf("returned after %v of backoff, want 0", waited)
		}
	})
}
```

- Inside the function passed to `synctest.Test`, the `time` package uses a fake clock that
  advances only when every goroutine in the bubble is blocked. `time.Sleep(time.Hour)` returns
  at once and `time.Since` is exact, so assertions on elapsed time use equality.
- `synctest.Wait` returns when the other goroutines in the bubble are blocked. It replaces
  sleeping "long enough" for a goroutine to reach a point.
- Goroutines blocked on real I/O or a mutex do not count as blocked, so keep the network and
  external processes out of the bubble. Every goroutine started in it has to exit before the
  function returns.
- Read `go doc testing/synctest` before first use.

Before Go 1.25, or when the code reads the wall clock for its value and not only for waiting,
inject the clock: a `now func() time.Time` field that defaults to `time.Now`, or an interface
with `Now` and `NewTimer`.

A deadline of a few milliseconds on the real clock is still a margin: on a loaded machine it
can pass before the code under test has started.

## HTTP, files and processes

- Serve the responses a client should handle from `httptest.NewServer`, and point the client
  at `srv.URL`. Cover a success, each status that maps to its own error, a malformed body and
  a handler that blocks until `r.Context()` is done, called with a short deadline. Assert on
  what the server received, such as the query after unescaping, as well as on what the client
  returned.
- Test a handler by calling it with `httptest.NewRequest` and an `httptest.NewRecorder`.
- A custom `http.RoundTripper` on the client's transport observes or fakes requests without a
  listener.
- Code that reads files through `fs.FS` is tested with `testing/fstest.MapFS`. Code that
  writes uses `t.TempDir()`.
- For a command, call its `run` function with arguments and buffers. A process test builds
  the binary once into a temporary directory and runs it with `os/exec`.
- A server under test listens on port 0 and reports the address it got. Picking a free port by
  listening and closing it lets another process take the port first. Wait for readiness by
  polling the address until it answers, not by sleeping.

## Golden files

Expected output that is long or structured lives in `testdata/`, which the go command
ignores. The test compares against the file and rewrites it under a flag:

```go
var update = flag.Bool("update", false, "rewrite golden files")
```

Run `go test ./pkg -update`, then read the diff of `testdata/` like any other change. A
golden file that was regenerated without being read asserts nothing.

## Fuzzing and differential tests

- A fuzz test, `func FuzzParse(f *testing.F)`, checks a property over generated input: no
  panic, a round trip returns the input, two implementations agree. Seed it with `f.Add` from
  the table cases. `go test` runs the seeds every time, and `go test -fuzz=FuzzParse
  -fuzztime=30s` searches for new input. A failure is saved under `testdata/fuzz/` and
  becomes a regression case to commit.
- A differential test compares two implementations on generated input and on every edge
  listed above. [Performance](performance.md) uses one when an implementation is replaced.

## Benchmarks

```go
func BenchmarkParse(b *testing.B) {
	data := loadCorpus(b) // setup is not timed
	b.ReportAllocs()
	for b.Loop() {
		Parse(bytes.NewReader(data))
	}
}
```

`b.Loop` is in Go 1.24 and later. It times only the loop body and keeps the compiler from
optimising the call away. Earlier code loops `for i := 0; i < b.N; i++` after `b.ResetTimer()`.
Running and comparing benchmarks is covered in [Performance](performance.md).

## Running

| Command | Use |
| --- | --- |
| `go test ./...` | Everything. Results of unchanged packages are cached. |
| `go test -run 'TestName/case' ./pkg` | One test or subtest. |
| `go test -race ./...` | With the race detector. Needs cgo on most platforms. |
| `go test -count=1 ./...` | Without the cache, for tests that depend on something the cache cannot see. |
| `go test -count=20 -run TestName ./pkg` | Repeats, to show a flaky test. |
| `go test -shuffle=on ./...` | Random order, to show tests that depend on each other. |
| `go test -cover ./...` | Coverage per package. `-coverprofile=c.out` then `go tool cover -func=c.out` for detail. |
