# Go by release

Checked against Go 1.27. Recall of Go usually stops a few releases back, so treat this page
and `go doc` as the authority, and `go doc pkg.Name` as the tie-breaker for a signature.

## What the go line decides

Besides setting the module's minimum Go version, the `go` line in `go.mod` selects:

- Language features. Using one that is newer than the line is a compile error that names the
  version, such as `requires go1.26 or later`. A `//go:build go1.N` line can lower the
  language version for one file.
- Runtime defaults that changed with a release, such as container-aware `GOMAXPROCS` from
  1.25. A module on an older line keeps the older default.
- Some `go vet` checks. Non-constant format strings are reported from 1.24, and the
  loop-variable capture check applies only below 1.22.

Standard library symbols are different: one that is newer than the `go` line still compiles
on a newer toolchain. `go vet` reports it, and from 1.27 `go test` does too and fails. So
before using anything in the tables below, compare its release with the `go` line. Raising the
line to get a feature is a compatibility change for everyone who builds the module. See
[Modules and toolchains](modules.md).

`go fix -diff ./...` shows where existing code could use a newer idiom that the `go` line
allows, and `go fix ./...` applies it (Go 1.26 and later).

## Language

| Since | Change |
| --- | --- |
| 1.21 | `min`, `max` and `clear` are builtins. A local function named `min` or `max` shadows them. |
| 1.22 | Each loop iteration has its own variable, so a closure or goroutine in the body captures that iteration's value. The `x := x` copy is no longer needed. Below 1.22 the variable is shared. |
| 1.22 | `for i := range n` counts from 0 to n-1. |
| 1.23 | `for x := range f` over an iterator function, with the types in `iter`. |
| 1.24 | Generic type aliases. |
| 1.26 | `new(expr)` allocates a variable holding the value: `new(42)`, `new(time.Now())`. It replaces pointer-to-value helpers. |
| 1.26 | A generic type can name itself in its own constraint: `type Adder[A Adder[A]] interface`. |
| 1.27 | Methods can declare type parameters: `func (b Box) As[T any]() (T, bool)`. Such a method cannot satisfy an interface method. |

## Standard library

| Since | Addition | Use it for |
| --- | --- | --- |
| 1.20 | `errors.Join`, several `%w` in one `fmt.Errorf` | An error with more than one cause |
| 1.21 | `log/slog` | Structured logging |
| 1.21 | `slices`, `maps`, `cmp` | Sorting, searching, cloning and comparing without hand-written helpers |
| 1.21 | `sync.OnceFunc`, `OnceValue`, `OnceValues` | Lazy initialisation and idempotent release |
| 1.21 | `context.WithoutCancel`, `AfterFunc`, `WithCancelCause` with `context.Cause` | Cleanup that outlives a cancellation, and its reason |
| 1.22 | Method and wildcard patterns on `http.ServeMux`, `r.PathValue` | Routing without a third-party router |
| 1.22 | `math/rand/v2` | Random numbers that are not secrets. The top-level functions need no seeding. |
| 1.23 | `slices.Collect`, `Sorted`, `maps.Keys`, `Values`, `All` | `slices.Sorted(maps.Keys(m))` for keys in order |
| 1.23 | Timers and tickers are collected without `Stop`, and their channels are unbuffered | No stale value is left after `Stop` or `Reset`, so the drain idiom is gone. Depends on the `go` line until 1.27, then always on. |
| 1.24 | `os.Root`, `os.OpenRoot` | File access that cannot leave a directory |
| 1.24 | `omitzero` JSON tag | Omitting a zero `time.Time` or struct, which `omitempty` keeps |
| 1.24 | `strings.Lines`, `SplitSeq`, `FieldsSeq`, and the same in `bytes` | Iterating over parts without building a slice |
| 1.24 | `crypto/rand.Text`, `runtime.AddCleanup`, `weak` | A random token, and a finalizer replacement |
| 1.25 | `sync.WaitGroup.Go` | Replaces `Add(1)`, `go` and `defer Done()` |
| 1.25 | `http.NewCrossOriginProtection` | CSRF protection without tokens |
| 1.26 | `errors.AsType[E](err) (E, bool)` | Replaces `errors.As` with a target variable |
| 1.26 | `slog.NewMultiHandler` | One logger writing to several handlers |
| 1.27 | `encoding/json/v2` and `encoding/json/jsontext` | The new JSON API. `encoding/json` now runs on it, so error texts differ from earlier releases. v2 rejects duplicate object keys and invalid UTF-8 by default. |
| 1.27 | `uuid` | UUIDs without a dependency |
| 1.27 | `strings.CutLast`, `bytes.CutLast` | Splitting at the last separator |

## Testing

| Since | Addition | Use it for |
| --- | --- | --- |
| 1.24 | `t.Context()` | A context cancelled when the test ends, before its cleanups run |
| 1.24 | `b.Loop()` | The benchmark loop, in place of `b.N` |
| 1.24 | `t.Chdir(dir)` | A working directory restored after the test |
| 1.25 | `testing/synctest`: `synctest.Test` and `synctest.Wait` | Fake time and deterministic goroutine scheduling. The experimental `synctest.Run` of 1.24 no longer exists. |
| 1.25 | `t.Output()`, `t.Attr` | A writer that logs to the test, and key-value metadata |
| 1.26 | `t.ArtifactDir()` | Files a test wants kept, with `go test -artifacts` |
| 1.27 | `synctest.Sleep`, `httptest.NewTestServer(t, h)` | An in-memory HTTP server that works inside a synctest bubble |

## Go command

| Since | Change |
| --- | --- |
| 1.21 | The `go` line is enforced and toolchains are downloaded on demand. |
| 1.23 | `go mod tidy -diff` checks without writing. `go vet` reports symbols newer than the `go` line. |
| 1.24 | `tool` directives in `go.mod`, `go get -tool` and `go tool name`. `go build` stamps the binary with the version from VCS tags. |
| 1.25 | `go get` and `go mod tidy` no longer add a `toolchain` line. The `work` pattern names every package in a workspace. An `ignore` directive hides a directory from `./...`. |
| 1.26 | `go fix` applies modernizers and `//go:fix inline` directives. |
| 1.27 | `go mod tidy` merges `require` blocks into two. `go test` fails on symbols newer than the `go` line. |
