# Threads and shared state

These rules apply to OS threads and to state shared between async tasks. For futures, runtimes
and cancellation, see [Async code](async.md).

## `Send`, `Sync` and borrowing

- A "not `Send`" error names the field or captured value that breaks it. Fix that cause: `Arc`
  for `Rc`, a `Mutex` or atomic for `RefCell`, `+ Send + Sync` on a trait object, or a lock
  guard that ends sooner.
- A spawned thread may outlive its caller, so it cannot borrow locals. When the work ends
  inside the call, `thread::scope` borrows them directly, joins every thread and propagates a
  panic:

  ```rust
  thread::scope(|s| {
      let handles: Vec<_> = data
          .chunks(size)
          .map(|chunk| s.spawn(move || chunk.iter().sum::<u64>()))
          .collect();
      handles.into_iter().map(|h| h.join().unwrap()).sum::<u64>()
  })
  ```

- Return results through `join` or write into disjoint `chunks_mut`. An
  `Arc<Mutex<Vec<_>>>` loses input order and adds contention.

## Locks

- A `Mutex<T>` protects data. Put fields that must change together inside one mutex, and keep
  a check and the action that depends on it under one guard. Two locks, two atomics or two
  guards cannot hold one invariant.
- A guard that is a temporary in the head of `match`, `if let` or `while let` lives to the end
  of the body. This loop holds the lock while each job runs, so the workers take turns:

  ```rust
  while let Ok(job) = rx.lock().unwrap().recv() {
      job();
  }

  // The guard ends with the `let` statement.
  loop {
      let job = rx.lock().unwrap().recv();
      let Ok(job) = job else { break };
      job();
  }
  ```

- Release the guard before calling out: a callback, blocking I/O, a send on a full channel or
  another lock. Copy out what the call needs first.
- `std::sync::Mutex` is not reentrant. A locking method that calls another locking method
  deadlocks or panics. Let public methods lock and private helpers take `&mut Inner`.
- A panic under a guard poisons the mutex, and `lock().unwrap()` spreads it to every other
  user. Keep that when the data may be half-updated. Use
  `lock().unwrap_or_else(PoisonError::into_inner)` when the data is valid wherever a panic
  can occur.

## Atomics

- An atomic makes one operation atomic, not a sequence. `if n.load(..) < max` followed by
  `n.fetch_add(1, ..)` lets two threads both pass the check. Use `compare_exchange` in a loop
  or `try_update` (Rust 1.95, which deprecates `fetch_update`), or a mutex.
- `Relaxed` suits an independent counter or flag. Use a `Release` store with an `Acquire` load
  when the value tells another thread that other data is ready. Beyond that, use a mutex.

## Channels

- A receive loop (`for msg in rx`) ends when every `Sender` is dropped, including the original
  that the workers' copies were cloned from. Drop it after spawning, or the loop and the join
  behind it never return.
- `mpsc::channel` is unbounded, so a fast producer grows memory without limit.
  `mpsc::sync_channel(n)` blocks the sender at `n`.

## Owners, panics and shutdown

- Keep each `JoinHandle` and join it. A dropped handle detaches the thread: its panic goes
  unseen and process exit can stop it mid-write. `join` returns `Err` for a panic.
- A panic inside a worker loop ends that worker, and the pool shrinks without notice. Catch it
  at the job boundary with `catch_unwind(AssertUnwindSafe(job))`.
- Shut down in order: stop accepting, drop the queue's senders, let workers drain, then join.
  A `Drop` that joins has to signal first.

## Testing

Make threads overlap on purpose. Use a `Barrier` or a channel as a gate so two threads are
inside the section at once, and assert that they were. A `sleep` only makes the overlap likely.
Give a test that can deadlock a timeout so it fails instead of hanging. Miri finds data races
in `unsafe` code.
