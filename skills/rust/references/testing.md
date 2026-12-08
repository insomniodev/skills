# Testing

## Choosing cases

- Derive cases from the contract before reading the implementation: the doc comment, the spec,
  the issue, what callers do. Then read the branches for cases the contract did not suggest.
- A test that no plausible change could break is cost with no return: a derived `Debug`, a
  getter, a mock that asserts the calls the code plainly makes.
- Take one case from each class of input and one on each side of every boundary: empty, one
  and many; the limit, one under and one over; zero, the maximum and overflow; duplicates;
  multi-byte and invalid text; each error variant. More values from a covered class add run
  time and no information.
- Scale the tests to the change. A request for two behaviours is met by tests of those two
  and their boundaries.
- Assert the specific result. `assert_eq!(parse(""), Err(ParseError::Empty))` fails for the
  wrong error, and `is_err()` passes for any. Use `assert!(matches!(..))`, or
  `std::assert_matches!` from Rust 1.96, and give `#[should_panic]` an `expected` message.
- Assert what consumers depend on. Compare exact bytes for a canonical encoding. For
  extensible JSON, parse the output and check required fields, types and compatibility with
  older inputs. Leave out incidental detail: an error's `Debug` text, hash-map order, timing,
  log lines and the sequence of private calls.
- Exercise the failures that have consequences, and check what was already written, committed
  or acknowledged when they occur.
- Use a property for a wide input space: a round trip, agreement with a simple reference or
  shared test vectors, an invariant, no panic on arbitrary input. Use `proptest` or a fuzz
  target when the project has one, or a seeded loop over generated inputs.

## Shape

- Put cases that share a shape in one table. Include the input in the assertion message so a
  failure identifies its row.

  ```rust
  let cases = [
      ("", ParseError::Empty),
      ("1m1h", ParseError::Order { at: 2 }),
  ];
  for (input, expected) in cases {
      assert_eq!(parse_duration(input), Err(expected), "input {input:?}");
  }
  ```

- Prefer the public API where it reaches the behaviour, so a refactor does not break the
  test. Each file in `tests/` links as its own crate, so a large set compiles faster as
  modules of one `tests/it/main.rs`.
- Check compile-time promises at compile time: a `compile_fail` doc test for a call that must
  be rejected, and `fn assert_send<T: Send>() {}` for auto traits.

## Isolation and determinism

- Tests in one binary run as parallel threads. Keep them off environment variables, the
  current directory, fixed paths and fixed ports. Use a temporary directory per test, port 0
  and injected configuration.
- Keep real time out. For a paused clock see [Async code](async.md#testing), and for gating
  threads on events see [Threads and shared state](concurrency.md#testing).
- Mark a test that needs a network, an external service or a specific platform with
  `#[ignore = "reason"]` or a feature, so the skipped check is visible in the results.

For process tests of a command, see [Command-line tools](cli.md#testing). For tests across a
language boundary, see [Language boundaries](ffi.md#webassembly-and-verification).

## Running

- While iterating, type-check with `cargo check --tests`, then run the narrow target:
  `cargo test -p <crate> <name>`, with `--lib` or `--test <file>` to skip other binaries. Run
  the full CI entry point once at the end.
- Use coverage (`cargo llvm-cov`) to find contract branches that no test runs. A line that
  ran without an assertion on its effect is not tested, so a percentage target rewards the
  wrong thing. Mutation testing (`cargo mutants` on the changed file) asks directly whether
  any test fails when the code changes.
