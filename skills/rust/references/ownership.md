# Ownership and borrowing

A borrow error identifies overlapping access, a move, or a lifetime the compiler cannot
justify. Look for the owner and the last use of the value. The flagged line can be some
distance from the API or state transition that needs changing.

## Narrow the borrow

If a helper only writes a log, borrowing the log allows the items to remain borrowed for reading:

```rust
for item in &self.items {
    record(&mut self.log, item);
}
```

For two mutable accesses, determine whether they refer to disjoint fields or elements.
Field borrows, `split_at_mut`, or a collection entry API can express that relationship.
When editing a collection during traversal, `retain` or a separate pass over selected keys
may fit. Check whether later decisions should see earlier edits before splitting the passes.

## Preserve state during cleanup

Suppose `close` needs mutable access to the enclosing state and expects the old name to remain
current until cleanup succeeds. A short-lived owned name preserves that contract:

```rust
if let Some(previous) = self.current.clone() {
    self.close(&previous)?;
}
self.current = Some(next);
```

Here `close` enters with the old name installed. An error skips the final assignment. If cleanup
only needs another field, borrowing that field separately can avoid the clone. Use
`Option::take` when cleanup should see an empty slot, or `Option::replace` when the successor
should already be visible. Those choices also determine what state a callback can observe.

## Lifetimes and sharing

- A borrowed view may live as long as its source allows. Return a reference linked to that
  source, or return owned data when the result must outlive it. A `Cow` can express either
  outcome when callers benefit from borrowing the common case.
- A `T: 'static` bound allows owned values and references valid for the whole program. An owned
  task can finish and drop its data promptly. Scoped threads can borrow from the enclosing
  scope when all of their work finishes there.
- A clone can give a caller an independent snapshot or share a resource through a handle.
  `Arc::clone(&handle)` makes shared ownership explicit. Check whether subsequent mutations
  must be visible to both users.
- Use interior mutability when the interface provides shared access and the operation needs
  mutation. A `RefCell` checks borrows at runtime. Keep its borrow short enough to allow any
  reentrant callbacks. For cross-thread mutation, protect the data and the entire operation
  that must appear atomic. For guards in futures, see [Async code](async.md).
- For graphs or views into a buffer, indices and offsets can avoid self-references. Account for
  removal, reuse and resizing when deciding how long an index remains valid. Replacing a
  compiler-checked borrow with an index introduces an invariant the implementation must uphold.
