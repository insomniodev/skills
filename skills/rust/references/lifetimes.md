# Lifetimes

A lifetime annotation describes how borrows relate. It never makes a value live longer. When
the data does not live long enough, change who owns it: return an owned value, move the owner
to an outer scope, or share it. An annotation is the fix only when the data lives long enough
and the compiler cannot see that.

## When to write one

Elision gives each elided input its own lifetime, and the output gets the lifetime of the only
input, or of `self` in a method. Write a lifetime where that rule is wrong or has no answer.

- **The result borrows from one of several inputs.** Name that input only.

  ```rust
  fn section<'d>(doc: &'d str, name: &str) -> Option<&'d str>
  ```

  With `'a` on both parameters this still compiles, and every caller must then keep `name`
  alive as long as the result.

- **A method returns data from the source a struct borrows, not from the struct.**

  ```rust
  impl<'a> Lexer<'a> {
      fn next_token(&mut self) -> Option<&'a str> { /* ... */ }
  }
  ```

  With the elided `Option<&str>`, each token borrows the lexer mutably. Holding two tokens
  fails with E0499 at the call site. Returning `String` would allocate per token to avoid
  writing `'a`.

- **A struct holds a reference.** This suits a view that lives inside one scope or call tree,
  such as a parser, iterator or guard. State that is stored, returned from the function that
  created its data, or sent to a thread or task should own its data. A lifetime parameter
  spreads to every type that contains the struct.

## Traps

- `&'a mut self` inside `impl<'a> Type<'a>`, like `&'a mut Type<'a>` in an argument, borrows
  the value for its whole life, so the second call fails with E0499. Write `&mut self`.
- `T: 'static` means the type holds no borrow shorter than `'static`. An owned `String`
  satisfies it and can be dropped at any time. When `spawn` asks for it, move owned data or a
  shared handle into the closure, or use a scope that lets the work borrow
  ([Threads and shared state](concurrency.md#send-sync-and-borrowing)). Adding `'static` to
  your own parameter passes the problem to every caller.
- "Missing lifetime specifier, consider `'static`" (E0106) on a return type with no reference
  parameter means the function returns a borrow of a local. Return an owned value.
- `Box<dyn Trait>` in a field or return type means `Box<dyn Trait + 'static>`. To box a value
  that borrows, write `Box<dyn Trait + '_>`.
- From edition 2024, a returned `impl Trait` captures every lifetime in scope, so the result
  keeps all reference arguments borrowed. List what it really uses:

  ```rust
  fn evens<'a>(v: &'a [u32], scratch: &mut Vec<u32>) -> impl Iterator<Item = u32> + use<'a>
  ```

  Before 2024 it captured type parameters only, and a borrowing result needed `+ '_`.
- A closure bound with `let` that returns a borrow of its argument, such as
  `|s: &str| s.trim()`, fails with "lifetime may not live long enough". Write a `fn`, or pass
  the closure directly to a function whose bound is `F: Fn(&str) -> &str`.
- A callback given borrows created inside the callee needs `F: Fn(&Row) -> &str`, which
  holds for any lifetime. With `<'a>` on the outer function and `Fn(&'a Row)`, the caller
  picks `'a` and the callee can no longer pass a local.
- `Cow<'a, str>` borrows in the common case and owns when a change was needed.

## Data that refers to itself

A struct cannot hold a reference into its own field. Do not build one with `transmute`, a raw
pointer or a `'static` cast.

- Store offsets, ranges or indices and produce the borrow in a method, such as
  `Document { text: String, line_starts: Vec<usize> }` with `fn line(&self, n: usize) ->
  Option<&str>`. An index is an invariant the code now upholds by hand, so decide how long it
  stays valid across removal, reuse and resizing.
- Or split the owner from the view: `Document` owns the text and `Lines<'_>` borrows from it.

To test that a call does not compile, see [Testing](testing.md#shape).
