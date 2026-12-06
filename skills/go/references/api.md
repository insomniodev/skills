# Packages and APIs

This is the standard style, for a new module and for what a repository has no habit for.
SKILL.md says how an existing repository's conventions take precedence.

## Layout

- A program keeps `main` in `cmd/<name>/main.go` and everything else under `internal/`. A
  module with one small program can keep `main.go` in the root.
- A library keeps its package in the module root, so the import path is the module path. It
  needs `internal/` only for code shared between its own packages.
- Name a package for what it provides, in one short lowercase word: `store`, `forecast`,
  `ringbuffer`. A package named `util`, `common` or `helpers` has no boundary and collects
  unrelated code. Callers write the package name before every identifier, so `store.Open`,
  not `store.OpenStore`.
- When two packages need each other, the lower one declares an interface for what it needs
  and the higher one implements it.
- Put the package comment, `// Package store ...`, above the package clause in one file, or
  in `doc.go` when it is long.

## Names and comments

- Use MixedCaps for every identifier, constants included: `maxRetries`, `DefaultTimeout`.
  Initialisms keep one case: `userID`, `HTTPClient`.
- Receivers are one or two letters taken from the type and the same on every method.
- A doc comment is a full sentence that starts with the identifier: `// Open returns ...`.
  For a type, say what a value is for, whether its zero value is usable and whether it is safe
  for concurrent use. For a function, say what callers cannot read from the signature: which
  errors can be matched, what a nil or empty argument means, who closes what, and for a
  parameter such as a time, which part of it is used.
- Comment the reason for anything a reader would otherwise want to undo, next to it: a
  suppressed lint with the linter named, a workaround with the issue it waits on.

## Types and construction

- Provide `New` when construction can fail or must set something up. Return an error for a
  value that comes from input and can be wrong at run time. A mistake in the calling code,
  such as a non-positive capacity, may panic: document it and name the package in the message.
- Take parameters as a plain struct when there are more than a few or they will grow. Its
  zero-valued fields mean the default. Functional options earn their place when callers
  outside the module need to add settings without breaking each other.
- Return an exported concrete type from an exported function. A caller cannot name an
  unexported one, so cannot store it in a field or pass it on.
- Signal absence with a second `bool` result or an error, not with a zero value that could
  also be data.
- For the constants of a closed set, `iota` suits values that stay in memory. Give persisted
  or wire values explicit numbers or strings, so reordering the list cannot change stored
  data. Start at one, or name the zero value, when unset has to be distinguishable.
- `var _ Interface = (*Type)(nil)` makes the compiler check an implementation that is
  otherwise only checked where it is used.
- A container that removes an element clears the slot it leaves, so a pointer in it can be
  collected.

## Compatibility

Within a major version, existing callers keep compiling and behaving. These break them:

| Change | Breaks |
| --- | --- |
| Removing, renaming or changing the signature of an exported identifier | Every caller |
| Adding a method to an exported interface | Every implementation outside the module |
| Adding a field to a struct that callers build without field names, or compare with `==` | Those callers |
| Changing which error is returned, or how it is wrapped | Callers that match it |
| Changing a default, an ordering or a documented panic | Callers that relied on it |

Add instead of changing: a new function beside the old one, a new optional interface that is
checked with a type assertion, a new field whose zero value keeps the old behaviour. Mark the
old identifier with a `// Deprecated:` paragraph that names its replacement. A change that
cannot be additive needs a new major version, which is a new module path from v2 on.

## Generics and iterators

- Write a type parameter when the same code would otherwise be duplicated per type or pass
  values through `any`. A function that only calls methods on its argument takes an interface.
- Use the loosest constraint the body needs: `any`, `comparable`, `cmp.Ordered`, or an
  approximation such as `~string` to accept named types. Before Go 1.27 a method cannot
  declare type parameters of its own, so an operation that needs one is a function.
- `var zero T` gives the zero value to return beside `false`.
- Look in `slices`, `maps` and `cmp` before writing a helper: sorting, searching, `Contains`,
  `Index`, `Compact`, `Clone` and comparison are there.
- Expose a sequence as an iterator, `iter.Seq[V]` or `iter.Seq2[K, V]`, when callers will
  range over it and a copy would be wasted. Name the method `All`, or for what it yields. The
  iterator stops when `yield` returns false. Return a slice when callers index, sort or keep
  the result. Either way, say whether the collection may be modified during the loop and what
  happens if it is.

## A library's tests and examples

A library's exported behaviour needs tests of its edges: empty, full, wrap-around, zero value
and the documented panics. An `Example` function in `example_test.go` is compiled and run by
`go test` against its `// Output:` comment and shown in the documentation, which keeps the
usage shown in the README from going stale.
