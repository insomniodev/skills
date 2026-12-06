---
name: go
description: Write, test, and review Go code, including package and API design, generics, errors, goroutines and context, command-line programs, HTTP clients and servers, performance work, modules and toolchains, dependency upgrades across major versions, and Bubble Tea terminal UIs. Use when a change or review requires reasoning about Go behaviour or its build, or when go.mod or a Go dependency is added, upgraded or migrated.
---

# Go

Start with the change the user requested and the behaviour callers rely on. Read the applicable
repository instructions, nearby code, and the tests or docs that describe that behaviour. Check
`go.mod`, the toolchain and the CI entry point when compatibility or verification depends on
them.

Preserve documented guarantees such as ordering, supported inputs, failure behaviour and wire
compatibility. If an implementation breaks a guarantee, fix the implementation. When the task
calls for changing a guarantee, update its callers, tests and documentation together.

Follow local conventions for layout, naming, imports, dependencies, error text, test shape and
formatting, including where they differ from common Go style. A repository that names constants
its own way, or repeats a small helper in each package, has made a choice. Read two or three
neighbouring files before writing a new one and write the new code the same way, in a new
package as much as in an old one. Where a local habit has a cost, such as constants that are
exported only because of how they are spelled, still follow it, and say what you noticed
instead of diverging or correcting it in passing. Consistency is what the next reader relies
on, and changing a convention is the owner's decision. The standard style in
[Packages and APIs](references/api.md) is for a new module and for what a repository has no
habit for.

Take facts from source, not from memory. For a dependency, that is its source at the version in
`go.mod`: recall of a package is often one major version behind, and the compiler only catches
the differences that change a signature. For the language and standard library, it is
`go doc` under the toolchain that runs: recall also trails Go itself, and the `go` line in
`go.mod` decides which behaviour applies. [Go by release](references/versions.md) lists what
recent releases added and changed. [Modules and toolchains](references/modules.md) shows how to
find a dependency's source.

## Design and packages

- Choose package boundaries around responsibilities that change together. Keep domain logic
  free of imports from the UI, transport or storage that drives it, so it can be tested
  without them. Keep helpers unexported and use `internal/` for code other modules should not
  import. Account for downstream users before narrowing an exported API.
- Define an interface where it is consumed and keep it to the methods that consumer calls.
  Return concrete types. Introduce an interface, option type, type parameter or constructor
  when it buys something concrete, such as a second implementation, a test seam, removing
  duplicated code or enforcing valid construction.
- Make the zero value usable or provide a constructor, and document which a type promises. A
  zero value that fails by accident on first use, such as a write to a nil map, is a defect.
  Make it work, or make it fail with a message that names the constructor. Silently dropping
  what it is given is neither. When a value is built late, input that arrives earlier has to
  be kept and applied at construction. Check both orders.
- Choose value or pointer receivers per type. A method on a value that returns the updated
  copy loses every change the caller does not assign back. A pointer-receiver setter called on
  a copy changes only the copy. A type that holds a lock or owns a resource is used by pointer.
- Give a closed set of values its own type, with typed constants and a `String` method, and
  decide what the zero value and an unknown value mean.
- Decode external data into an unexported type shaped like the wire format, then convert it
  to the type the package exposes. Validate in the conversion, so a missing or malformed field
  is an error there and not a zero value further in.
- An exported identifier is a promise to every caller outside the package, and so are the
  errors a function returns. [Packages and APIs](references/api.md) lists the changes that
  break them. Give each exported identifier a doc comment.

## Errors and values

- Return enough information for the caller that decides whether to retry, continue or stop.
  Add context where its meaning is known, naming the operation and its subject. Wrap with `%w`
  when callers may inspect the cause, and with `%v` when the cause should stay private. Handle
  an error once: log it or return it.
- Test errors with `errors.Is` and `errors.As`. A `==` comparison or a type assertion stops
  matching as soon as any function between adds a wrap. When several causes matter, keep all
  of them with `errors.Join` or more than one `%w`.
- Do the operation and inspect its error instead of checking first. `os.Stat` followed by
  `os.Open` can race with another process, and `errors.Is(err, fs.ErrNotExist)` on the open
  says the same thing.
- Check what is lost when an error is discarded. A failed `Close` or `Flush` on a file being
  written is a failed write, so a bare `defer f.Close()` suits only files that are read. A file
  another process or a later run depends on is written to a temporary file in the same
  directory and renamed into place.
- `os.Exit` and `log.Fatal` skip deferred calls. Keep them in `main` and let a function that
  returns an error or a status own the work and the cleanup.
- Reserve panics for broken invariants and programmer errors, and make the invariant clear.
  Recover only at a boundary that can contain the failure, such as one request of a server.
- A nil pointer stored in an interface is not a nil interface. Return a literal `nil` for
  success, and declare a variable that may stay nil with the interface type. Writing to a nil
  map panics.
- Slices and maps are shared by reference. `append` may or may not copy, so copy a slice before
  keeping one the caller can still modify, and before returning one the type still owns. Map
  iteration order changes between runs, so sort before producing output.
- A `defer` runs when the function returns, not at the end of a loop iteration. Move the body
  of a loop that opens something into its own function.
- Choose integer conversions and overflow behaviour for the domain. A conversion to a narrower
  type truncates silently. Make units clear, use `time.Duration` for intervals and
  `time.Since` for elapsed time.

## Concurrency

- Give every goroutine an owner that waits for it and knows how it stops. Pass
  `context.Context` as the first parameter of work that can block, and return when it is
  cancelled. A type that starts a goroutine gets a way to stop it that is safe to call twice.
- Wait in a `select` that includes `ctx.Done()`. A bare `time.Sleep` or channel operation
  cannot be interrupted, so cancellation is noticed only after it ends.
- Decide which state is shared, then guard it with a mutex or give it to one goroutine that
  others reach through a channel. Every access takes the lock, including reads from a
  background goroutine. Do not copy a struct that holds a lock.
- Define what happens to accepted work on overload, failure and shutdown. Bound the number of
  goroutines when the input is unbounded. Work that must finish after cancellation, such as
  draining or saving on shutdown, needs a context that is not the cancelled one.
- In an event loop, such as a UI update function or a request multiplexer, return quickly and
  move I/O into work that reports back with a message. Tag the request so a reply that arrives
  after the user moved on can be recognised and dropped.
- The race detector reports only races that happen during the run. Shared state is covered
  when a test makes the goroutines overlap under `-race`.

[Concurrency](references/concurrency.md) has the patterns for each of these.

## Tests and verification

- For a bug, cover the observable difference with a regression test. Run it against the broken
  behaviour when feasible, and with `-race` when shared state changed.
- Assert what consumers depend on. Test a pure update or conversion function directly with
  constructed inputs. Use a process test when behaviour depends on flags, pipes, exit status
  or signals. A test has to be able to fail: check the error, and take expected values from
  the specification, not from the code under test.
- Keep real time and the network out of tests. Run timer and timeout logic under fake time, or
  inject the clock, so a test neither waits nor depends on a margin. Serve HTTP from
  `net/http/httptest`. [Testing](references/testing.md) covers both, with golden files,
  fuzzing and benchmarks.
- Run the relevant checks through the repository's CI entry point. In a module without one,
  typical checks are `gofmt -l .` with no output, `go vet ./...`, `go build ./...` and
  `go test ./...`, plus `go mod tidy -diff` when imports or dependencies changed. Use the
  linter configuration the project has and do not introduce one unasked.
- A build that passes shows the code type-checks. Where tests do not cover the change, run the
  program. When a dependency or rendering changed, build the previous commit beside the new
  one and compare both on the same input.
- Keep the user's state out of a run. A program that writes under the home or config directory
  can be pointed at a scratch `HOME` or `XDG_CONFIG_HOME`.
- Report the checks run and any material gaps, including the Go version that actually ran. It
  can differ from the installed one when the toolchain is downloaded on demand. Report
  problems you found next to the change and left alone.

## Reviewing

- Read around the diff: the callers of each function whose results or errors changed, the
  implementations of each interface that changed, and every goroutine that can reach state the
  change made shared. Read the new tests for what they cannot catch.
- Run the build, `go vet` and the tests with `-race`, and say what they showed.
- Give a concrete input, caller or maintenance cost for each finding. Put what blocks the
  merge first and keep observations apart from defects. A local convention is not a finding,
  and neither is code that is correct under the module's `go` line.

## References

- For layout, naming, doc comments, exported APIs, generics and iterators, see
  [Packages and APIs](references/api.md).
- For goroutine lifetimes, context, bounded work, shutdown and timers, see
  [Concurrency](references/concurrency.md).
- For test shape, fakes for time, HTTP and files, golden files, fuzzing and benchmarks, see
  [Testing](references/testing.md).
- For `main`, flags, exit status, streams, signals, files, and HTTP clients and servers, see
  [Programs and services](references/programs.md).
- For making code faster or lighter, see [Performance](references/performance.md).
- For what each Go release since 1.21 added or changed, see
  [Go by release](references/versions.md).
- For `go.mod`, the `go` and `toolchain` lines, dependency changes and reading a dependency's
  source, see [Modules and toolchains](references/modules.md).
- For linters, generated code, CI and release builds, see [Tooling](references/tooling.md).
- For moving to a new major version of a dependency, see
  [Major-version upgrades](references/upgrades.md).
- For Bubble Tea, Bubbles and Lip Gloss, see [Bubble Tea](references/bubbletea.md).
