# Performance and zero-cost abstractions

A zero-cost abstraction compiles to the code you would have written by hand. That holds in an
optimised build. The price is compile time and code size, and a debug build runs the same code
many times slower because nothing is inlined.

## Free at run time

- **Iterator chains.** `map`, `filter`, `zip`, `chunks` and `windows` fuse into one loop and
  drop the bounds checks an index loop keeps. `collect` once, at the end, only when a
  collection is needed. Return `impl Iterator<Item = T>` when the caller only iterates.
- **Generics and `impl Trait`.** Each use is compiled for its concrete type and inlined. A
  closure passed as `impl Fn` costs no allocation and no indirect call.
- **Newtypes and marker types.** `struct UserId(u64)` has the layout of `u64`, and a
  zero-sized or `PhantomData` marker occupies no memory. Units, identifiers, validated values
  and typestate (`Conn<Open>`) cost nothing at run time.
- **Niche-filled options.** `Option<&T>` and `Option<NonZero<u32>>` are the size of the inner
  type.
- **Borrowed views.** `&str` and `&[T]` with `split`, `trim` and `strip_prefix` look at
  existing data, and moving a `Vec` copies only its handle.
- **Futures.** An `async fn` allocates nothing until it is boxed or spawned.

## Costs to choose

Each is right in some design. Keep them out of a hot loop unless they are meant to be there.

- **Allocation.** `to_string`, `format!`, `collect` and `clone` of owned data. Borrow, write
  into a caller's buffer with `write!`, reuse a buffer with `clear`, or size it once with
  `with_capacity`.
- **Shared ownership.** An `Arc` clone is an atomic update that contends across threads, and
  every `RefCell` borrow or lock acquisition is paid again on each access.
- **Dynamic dispatch.** `dyn Trait` is an indirect call that blocks inlining, and
  `Box<dyn Trait>` allocates. It suits a heterogeneous collection or a plugin boundary.
- **Indexing.** `v[i]` checks bounds on each access unless the optimiser can prove the index.
  Iterate, `zip` two slices, or slice once to the needed length before the loop.
- **Code size.** A large generic function is compiled again for every type. Keep the generic
  part thin and call a non-generic inner function:

  ```rust
  pub fn load(path: impl AsRef<Path>) -> io::Result<Config> {
      fn inner(path: &Path) -> io::Result<Config> { /* the real work */ }
      inner(path.as_ref())
  }
  ```

- **Unbuffered I/O.** Each read or write on a `File`, socket or `Stdout` is a system call.
  Wrap it in `BufReader` or `BufWriter`, and lock stdout once for a run of writes.
- **Cost behind a short call.** `Vec::remove(0)` shifts every element (use `VecDeque`).
  `contains` on a `Vec` inside a loop is quadratic (use a set). `chars().nth(i)` walks the
  string.

## Measuring

- Measure before changing code for speed, and report the numbers. Use `--release` with the
  project's harness, such as `criterion` or `cargo bench`, and pass inputs and results through
  `std::hint::black_box` so the work is not folded away.
- Find the hot spot with a profiler before rewriting. Cost matters where it repeats. One
  allocation at startup does not justify threading lifetimes through an API.
- Use `get_unchecked` or other `unsafe` for speed only when a benchmark shows the safe form is
  the bottleneck and its precondition is proved at that spot.
