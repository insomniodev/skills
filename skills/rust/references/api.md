# API design, errors and values

## Shaping an API

- Choose module boundaries around responsibilities that change together. Keep internal details
  private and account for downstream users before narrowing a published API.
- Use an enum when each case carries different data or needs different handling. Match variants
  explicitly when adding one should force a decision, such as assigning a wire code. A shared
  fallback is appropriate when the contract gives future variants the same behaviour.
- Give interchangeable-looking arguments names or types when swapping them would be a bug.
  Introduce a trait, dependency or builder when it buys something concrete, such as enforcing
  valid construction, supporting multiple input types, or reusing a tested implementation.
- A function that grows a buffer needs access to the owning buffer, not a slice of it.
- Establish the output order callers need. Preserve input order when positions carry meaning.
  Sort a batch that promises a canonical order, with a defined tie-break. `HashMap` and
  `HashSet` iterate in an order that differs between runs.

## Errors

- Decide what a successful result guarantees. A best-effort inventory can return entries and
  warnings for unreadable directories. A verifier promising complete coverage must surface an
  incomplete check even when every entry it could read passed.
- Return enough information for the caller that decides whether to retry, continue or stop.
  Use `Option` for expected absence and `Result` when the reason matters. Check what is lost
  when a conversion such as `.ok()` discards an error. Where an invariant justifies a panic,
  state the invariant in an `expect` message or a comment.
- A warning is a finding. An unused `Result`, future or iterator adaptor is work that did not
  happen. `#[allow]` and `let _ =` are for a result you chose to discard, with the reason
  stated beside it.
- Attach context where its meaning is known. For example, a read and a flush can both return
  `io::Error` but need different diagnostics. When exposing a cause via `Error::source`, give
  the outer error its own context so a reporter can print the chain once.
- `Drop` cannot report a failure and does not run after `process::exit`, so flush a
  `BufWriter` yourself. `let _ = guard` drops at once. `let _guard = guard` holds to the end
  of the scope.

## Values that panic or change silently

- Where the value comes from outside, replace the panicking form with the checked one:

  | Panics | Checked form |
  | --- | --- |
  | `v[i]`, `&v[a..b]` | `get`, `split_at_checked`, `first`, `last` |
  | `&s[a..b]`, also at an offset inside a multi-byte character | `s.get(a..b)`, `strip_prefix`, `split_once` |
  | unsigned `len() - 1`, `a - b` | `checked_sub`, `saturating_sub` |
  | `a / b` with a zero divisor | `checked_div` |

- `as` truncates, wraps or saturates without a signal. Use `TryFrom` for a range that must be
  checked.
- Integer overflow panics in a debug build and wraps in release, so a debug test run does not
  show release behaviour. Use checked, saturating or wrapping arithmetic when the result at a
  limit matters.
- Make units clear. Use a monotonic clock for elapsed time and wall time for a timestamp.
- Decide which floating-point values are meaningful. If a value must be finite and positive,
  check both properties. Where infinities, signed zero or NaNs carry meaning, preserve them.
  Sort with `total_cmp`, since `partial_cmp(..).unwrap()` panics on a NaN.
