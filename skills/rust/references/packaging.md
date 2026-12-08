# Cargo packaging and compatibility

## Toolchain and minimum supported Rust version

A toolchain pin selects what contributors or CI run in this checkout. The manifest's
`rust-version` declares the minimum Rust version the package supports. A library can use both,
for example to format with one pinned toolchain while checking that downstream users can build
with an older compiler.

Define which packages, targets and features the minimum covers and what users should be able
to do on it. Build those configurations on the declared minimum. If running tests, examples
or development tools on that compiler is part of the promise, exercise those too. CI can run
formatting, Clippy and other development checks on a separate toolchain.

Use dependency metadata to investigate build failures. A lockfile can include dependencies
for other targets or workspace members. Taking the highest `rust-version` across that file
can overstate the minimum for a particular build. Check the dependency graph for the failing
package, target and features, and account for the version a downstream build can resolve.

## Editions

Code written from memory tends to assume edition 2021. Edition 2024 (Rust 1.85) changed:

- What a returned `impl Trait` borrows. See [Lifetimes](lifetimes.md#traps).
- A temporary in an `if let` head, such as a lock guard, is dropped before the `else` block,
  and one in a block's tail expression before the block's locals.
- `std::env::set_var` and `remove_var` are `unsafe`, and a reference to a `static mut` is an
  error.
- `gen` is a reserved word, and let chains (Rust 1.88) are available.
- The default resolver becomes 3, which prefers dependency versions compatible with the
  declared `rust-version`.

## Lockfiles and checks

- A committed `Cargo.lock` is useful for reproducible application builds and CI. Use
  `--locked` on resolution-sensitive checks when the repository supplies a current lockfile
  and wants a changed resolution to fail. With a project that intentionally omits its lockfile,
  let Cargo resolve dependencies normally on a fresh checkout.
- Match local commands to CI's actual toolchain, components, packages, features and targets.
  For example, a workspace that tests all members and enforces its committed lockfile can
  run `cargo test --workspace --locked`. Exercise supported feature combinations individually
  when combining them would be invalid or would hide a default-build failure.
- Choose lint levels the project intends to maintain. If CI denies warnings on moving stable,
  a compiler update can introduce a new failure. Report which toolchain actually ran.

## Workspace and release details

Cargo reads build profiles from the workspace root. Members can inherit common fields from
`[workspace.package]`, dependency specifications from `[workspace.dependencies]`, and lints
from `[workspace.lints]`. A member opts into the workspace lints with `workspace = true` under
`[lints]`. Share settings where members really have the same policy.

For a distributable crate, check the manifest metadata, README, license and the files Cargo
will include with `cargo package --list`. Respect the project's chosen license and publication
destination. For an internal crate, `publish = false` can express that intent. A CLI README
benefits from a runnable example and meaningful exit codes. For a library, show a caller using
the public API and document compatibility guarantees it can rely on.
