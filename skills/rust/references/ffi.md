# Boundaries with other languages

Start with the host's actual ABI and calling conventions. Check how values are represented,
who owns each allocation, which threads can call the interface, and how errors reach the host.

## Representing values

- Match the foreign declarations, including integer widths, signedness, calling convention
  and struct layout. Use `#[repr(C)]` for structs shared by layout and check each field's ABI
  too. A `size_t` in a native C API follows the target width. A fixed-width wire field keeps
  its specified width across targets.
- Receive untrusted discriminants as integers so unknown values can be rejected before creating
  a Rust enum. The same validity issue applies to a Rust `bool`. Centralize conversions when
  the numeric values form a public contract.

  ```rust
  impl TryFrom<u32> for Mode {
      type Error = Status;
      fn try_from(code: u32) -> Result<Self, Status> {
          match code {
              0 => Ok(Mode::Read),
              1 => Ok(Mode::Write),
              _ => Err(Status::InvalidArgument),
          }
      }
  }

  impl Status {
      fn code(self) -> i32 {
          match self {
              Status::Ok => 0,
              Status::InvalidArgument => 1,
              Status::NotFound => 2,
          }
      }
  }
  ```

## Pointer validity and safe wrappers

Check what the interface can observe, such as a supported mode or a length within the protocol
limit. A non-null address and a plausible length cannot establish that memory is live,
initialized or accessible. At a raw interface, document each caller obligation in the Rust
`# Safety` section and in the foreign-facing declaration or docs.

For `slice::from_raw_parts`, the pointer must be non-null and aligned even for an empty slice.
If the foreign API permits null with length zero, handle that case before constructing the
slice. For a nonempty slice, the range must contain initialized, valid elements of the Rust
type in one readable allocation. The byte size must fit in `isize::MAX` and the address range
must not wrap. The storage must stay valid for the borrow and obey Rust's aliasing rules.
A mutable slice requires exclusive access.

Expose a safe Rust wrapper when its types, ownership and checks uphold every precondition for
safe callers. For example, a slice can supply the address and length for a synchronous C read
that finishes using the memory before returning. If C retains the pointer, the wrapper must
keep its storage valid through the final access. Keep an interface `unsafe` when its caller
must establish an unchecked memory guarantee. Explain why each unsafe operation is sound.

## Ownership, callbacks and failure

- Pair each allocation with the release operation its allocator expects. Document whether
  the caller owns or borrows the result, when it expires, and which values the destructor
  accepts. An opaque handle lets multiple instances have independent lifetimes.
- Specify thread affinity and reentrancy. Thread-local storage gives each thread a different
  instance. Shared mutable state accessed by multiple threads needs synchronization. If a host
  callback can reenter, finish the state transition, release borrows and locks, then invoke it.
  If work resumes afterward, account for changes made by the callback. For a protocol that
  disallows reentry, document the restriction and how an overlapping call is handled.
- Decode return codes according to the foreign API. Some indicate partial progress or the
  end of iteration. For an ordinary `extern "C"` interface, report expected failures through
  its error convention. A Rust panic reaching that non-unwinding boundary aborts the process.
- Check declarations against the foreign header or generate them with the project's binding
  tool. In Rust 2024, use `unsafe extern` blocks for foreign declarations and
  `#[unsafe(no_mangle)]` for exports that need that exact symbol name.

## WebAssembly and verification

Use the target and host to determine available I/O, clocks, imports and memory layout. A host
unit test can miss width differences, missing exports or a binding that decodes the wrong
status. Load the built artefact through its real host when the interface changes. For a
checked-in module, use the project's reproducible build and compare the resulting artefact.

Test invalid argument *values* using storage that satisfies the memory contract. Exercise
documented null cases, unknown codes, error reporting and any promised state after rejection.
For callback-capable interfaces, exercise reentry or cross-thread use when supported. Miri can
check supported Rust-side paths that manipulate raw memory.
