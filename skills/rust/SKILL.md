---
name: rust
description: Write, test, and review Rust code, including ownership, borrowing and lifetimes, API design, performance, threads and async tasks, tests, CLI and FFI boundaries, and Cargo packaging. Use when a change or review requires reasoning about Rust behaviour or its build, or to resolve a borrow, lifetime or `Send` error.
---

# Rust

Start with the change the user requested and the behaviour callers rely on. Read the applicable
repository instructions, nearby code, and the tests or docs that describe that behaviour. Follow
local conventions.

Preserve documented guarantees such as ordering, supported inputs, failure behaviour and wire
compatibility. If an implementation breaks a guarantee, fix the implementation. When the task
calls for changing one, update its callers, tests and documentation together. In review, give a
concrete input, caller or maintenance cost for each finding.

Take facts from source, not from memory. Recall of a crate is often a major version behind, so
read a dependency at its `Cargo.lock` version under `~/.cargo/registry/src/`. The manifest's
`edition` and `rust-version` decide which language rules apply.

## Compiler errors

- A borrow, lifetime or `Send` error means the code does not yet say who owns a value, who else
  needs it, or for how long. Decide that, then change the code to say it. The fix often belongs
  in a signature or data structure away from the flagged line.
- These silence most such errors without answering the question: `.clone()` or `.collect()` on
  data that was only read, `Rc<RefCell<_>>` or `Arc<Mutex<_>>` around a value with one owner,
  a `'static` bound, one `'a` on every reference, `Box::leak`, `transmute` and
  `unsafe impl Send`. Use one only when you can name the design it serves. A compiler `help:`
  that suggests one gets the same scrutiny.

## Design

- Let signatures express the work. Borrow for access, take ownership for consumption or
  transfer, and accept `&str`, `&[T]` or `&Path` when that is all the operation needs.
- Indexing, slicing, arithmetic and `as` can panic or change a value silently. Use their
  checked forms on input you do not control.
- Choose shared ownership, a lock, or a worker that owns a resource according to who must see an
  update and which operations must be atomic. Define what happens to accepted work on overload,
  worker failure and shutdown, queued work included.
- Give every thread and task an owner that waits for it and observes its panic or error.

## Tests and verification

- A test earns its place by the defect it would catch, not by the lines it runs. Take expected
  values from the contract, never from the output of the code under test. When the two
  disagree, the test follows the contract, fails, and is reported.
- For a bug, add a regression test at the narrowest level that shows the failure, and see it
  fail against the broken behaviour.
- Do not reach green by weakening an assertion, adding `#[ignore]` or leaving `todo!()`
  behind. A failing test you cannot fix within the task stays visible.
- Run the repository's CI entry point. Without one, run `cargo fmt --check`,
  `cargo clippy --all-targets` and `cargo test`, matching the project's features, lockfile
  policy and toolchain.
- Propose `cargo update`, `cargo fix`, an edition bump or a new dependency before doing it.
- Exercise the actual caller when a boundary changes. Report the checks run and any gaps,
  including toolchains or targets left unverified.

## References

Read only the page the work needs.

- [Ownership](references/ownership.md): a borrow or move error, editing a collection while
  traversing it, clone or move or share.
- [Lifetimes](references/lifetimes.md): writing or fixing a lifetime, `'static`, a struct that
  borrows, `impl Trait` and `dyn`, data that refers to itself.
- [API design, errors and values](references/api.md): enums, error types, panicking syntax,
  numeric conversion, overflow, floats, `Drop`.
- [Performance](references/performance.md): what is free at run time, what costs, measuring.
- [Threads and shared state](references/concurrency.md): `Send`, `spawn`, lock guards,
  atomics, channels, shutdown.
- [Async code](references/async.md): spawning, cancellation, `select!`, anything held across
  an `.await`.
- [Testing](references/testing.md): choosing cases, test shape, isolation, coverage, fast runs.
- [Language boundaries](references/ffi.md): C or WebAssembly interfaces.
- [Command-line tools](references/cli.md): streams, partial results, exit status.
- [Packaging](references/packaging.md): editions, toolchains, minimum Rust versions,
  lockfiles, CI.
