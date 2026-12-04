---
name: rust
description: Write, test, and review Rust code, including ownership and API design, async tasks, CLI and FFI boundaries, and Cargo packaging. Use when a change or review requires reasoning about Rust behaviour or its build.
---

# Rust

Start with the change the user requested and the behaviour callers rely on. Read the applicable
repository instructions, nearby code, and the tests or docs that describe that behaviour. Check
the manifest, toolchain and CI entry point when compatibility or verification depends on them.

Preserve documented guarantees such as ordering, supported inputs, failure behaviour and wire
compatibility. If an implementation breaks a guarantee, fix the implementation. When the task
calls for changing a guarantee, update its callers, tests and documentation together. Follow
local conventions for layout, imports, dependencies and formatting. In review, give a concrete
input, caller or maintenance cost for each finding.

## Design and ownership

- Choose module boundaries around responsibilities that change together. Keep internal details
  private and account for downstream users before narrowing a published API.
- Use an enum when each case carries different data or needs different handling. Match variants
  explicitly when adding one should force a decision, such as assigning a wire code. A shared
  fallback is appropriate when the contract gives future variants the same behaviour.
- Give interchangeable-looking arguments names or types when swapping them would be a bug.
  Introduce a trait, dependency or builder when it buys something concrete, such as enforcing
  valid construction, supporting multiple input types, or reusing a tested implementation.
- Let signatures express the work. Borrow for access, take ownership for consumption or transfer,
  and accept a slice, string slice or path when that is all the operation needs. A function
  that grows a buffer needs access to the owning buffer.
- For a borrow conflict, identify who needs access and for how long. Before replacing a clone
  with a move, check what other code can observe during the transition and on failure.
- Choose shared ownership, a lock, or a worker that owns a resource according to who must see an
  update and which operations must be atomic. Define what happens to accepted work on overload,
  worker failure and shutdown. Account for queued work as well as active workers.
- Establish the output order callers need. Preserve input order when positions carry meaning.
  Completion order can be useful for streaming. Sort a batch when it promises a canonical order,
  accounting for tie-breaks, buffering and the delay before the first result.

## Errors and values

- Decide what a successful result guarantees. A best-effort inventory can return entries and
  warnings for unreadable directories. A verifier promising complete coverage must surface an
  incomplete check even when every entry it could read passed.
- Return enough information for the caller that decides whether to retry, continue or stop.
  Use `Option` for expected absence and `Result` when the reason matters. Check what is lost
  when a conversion such as `.ok()` discards an error. Where an invariant justifies a panic,
  make the invariant clear.
- Attach context where its meaning is known. For example, a read and a flush can both return
  `io::Error` but need different diagnostics. When exposing a cause via `Error::source`, give
  the outer error its own context so a reporter can print the chain once.
- Choose numeric conversions and overflow behaviour for the domain. Use `TryFrom` for a range
  that must be checked, and checked, saturating or wrapping arithmetic when the result at a
  limit matters. Make units clear. Use a monotonic clock for elapsed time and wall time for a
  timestamp.
- Decide which floating-point values are meaningful. If a value must be finite and positive,
  check both properties. Where infinities, signed zero or NaNs carry meaning, preserve them and
  choose equality and ordering accordingly.

## Tests and verification

- For a bug, cover the observable difference with a regression test. Run it against the broken
  behaviour when feasible. Choose the narrowest level that exercises the failure, such as a unit
  test for a conversion or a process test for an exit status. Add another level when it catches
  a distinct failure. Reuse existing coverage.
- Assert what consumers depend on. Compare exact bytes for a canonical encoding. For extensible
  JSON, parse the output and check required fields, types and compatibility with older inputs.
  Shared test vectors can check agreement across implementations. A round trip or a comparison
  against a simple reference can cover cases that are hard to enumerate.
- Exercise consequential failures, including what was already written, committed or acknowledged.
  Synchronize concurrent tests on observable events. Use a controlled clock for timer logic.
  Identify tests that need an external resource or a specific platform so a skipped check is
  visible in the results.
- Run the relevant checks through the repository's CI entry point. In a crate without one,
  typical checks are `cargo fmt --check`, `cargo clippy --all-targets` and `cargo test`.
  Match package, target, feature, lint and toolchain settings to what the project supports.
  Add `--locked` to Cargo build or test commands when the project supplies a current lockfile
  and intends to enforce that resolution.
- Exercise the actual caller when a boundary changes, and regenerate affected checked-in
  artefacts with the project's build. Report the checks run and any material gaps, including
  toolchains or targets that remain unverified.

## References

- For borrow conflicts, lifetimes and shared state, see [Ownership](references/ownership.md).
- For future execution, cancellation, locks and shutdown, see [Async code](references/async.md).
- For C or WebAssembly interfaces, see [Language boundaries](references/ffi.md).
- For streams, partial results and exit status, see [Command-line tools](references/cli.md).
- For manifests, toolchains, minimum Rust versions and CI, see [Packaging](references/packaging.md).
