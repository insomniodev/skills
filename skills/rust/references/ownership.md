# Ownership and borrowing

A borrow error names two accesses that overlap, or a use after a move. Find the owner and the
last use of each access, then decide which case applies:

- The accesses touch different data. Say so, as in [Disjoint access](#disjoint-access).
- One access can end before the other begins. Reorder, or shorten the first.
- Two parties need the value past this point. See [Clone, move or share](#clone-move-or-share).

For an error about how long a reference lives, see [Lifetimes](lifetimes.md).

## Disjoint access

A method call borrows all of `self`, even when its body uses one field. Borrows of different
fields in one function body do not conflict.

```rust
// error[E0502]: the loop borrows `self.jobs` and `record` borrows all of `self`
for job in &self.jobs {
    self.record(job);
}

// `record` only writes the log, so its signature says so:
// fn record(log: &mut Vec<String>, job: &Job)
for job in &self.jobs {
    Self::record(&mut self.log, job);
}
```

Cloning `self.jobs` would also compile, and would copy every job to hide a signature that asks
for more than it uses. `let Self { jobs, log, .. } = self;` gives the same split.

For two elements of one collection, use `split_at_mut`, `get_disjoint_mut` (Rust 1.86) or
`iter_mut`. An index loop also compiles, and removes the compiler's protection against editing
the collection mid-pass.

To edit while traversing, use `retain_mut`, `extract_if` or the `entry` API. When edits depend
on a scan, apply them in a second pass, after checking whether later decisions should see
earlier edits.

## A conditional return of a borrow

The compiler rejects a correct get-or-insert that returns `self.assets.get(key)` early and
inserts otherwise, because a borrow returned on one path counts as live on the other (E0502).
Change the shape. Do not return a clone.

```rust
// Accepted: test first, then borrow once for the return.
if !self.assets.contains_key(key) {
    let asset = self.loader.load(key)?;
    self.assets.insert(key.to_owned(), asset);
}
Ok(&self.assets[key])
```

## State during a transition

To move a value out from behind `&mut`, something must take its place: `mem::take` leaves the
default, `mem::replace` a value you choose, `Option::take` leaves `None`. Code that runs in
between sees the placeholder, and an early return leaves it there.

Suppose `close` needs mutable access to the enclosing state and expects the old name to remain
current until cleanup succeeds. A short-lived owned name preserves that contract:

```rust
if let Some(previous) = self.current.clone() {
    self.close(&previous)?;
}
self.current = Some(next);
```

An error skips the final assignment. If cleanup only needs another field, borrow that field
and drop the clone. Use `Option::take` when cleanup should see an empty slot, or
`Option::replace` when the successor should already be visible.

## Clone, move or share

| Tool | What it commits to | Right when |
| --- | --- | --- |
| Move | The previous holder can no longer use the value. | One party needs it from here on. |
| `.clone()` | Two values. A change to one is not seen by the other. | The caller keeps a snapshot, or the value is a handle. |
| `Rc`, `Arc` | Several owners, freed with the last. A cycle never frees. | No single scope outlives every user. |
| `RefCell` | The borrow rule moves to run time, where a violation panics. | An interface gives `&self` and the operation must mutate. |

- Before replacing a clone with a move, check what other code can observe during the
  transition and on failure.
- Write `Arc::clone(&handle)` so a reader can tell a shared handle from a deep copy.
- Keep a `RefCell` borrow shorter than any call that might reenter.
- A `move` closure takes everything it mentions. Bind the field or handle it needs first.
- For state shared across threads, see [Threads and shared state](concurrency.md). For
  structures whose parts refer to each other, see
  [Data that refers to itself](lifetimes.md#data-that-refers-to-itself).
