# Async code

Identify who polls the future, who owns its resources and what happens if the caller stops
waiting. The runtime determines spawning, cancellation and shutdown behaviour. The examples
below use Tokio.

## Execution and ownership

- An `async fn` captures its arguments when called and runs its body when polled, even if it
  contains no `.await`. Dropping an unpolled future skips the body. Before making a helper
  synchronous, check whether callers rely on deferred effects, a trait signature, or a future
  they can pass to a combinator. Ordinary parsing and decisions can stay synchronous when
  eager execution fits.
- Choose between returning a future and spawning work based on who drives it and observes its
  completion. With Tokio, `spawn` requires a `Send + 'static` future and output.
  `spawn_local` supports thread-confined futures on a local executor. A library that owns
  background tasks should expose how their failures and shutdown affect its callers.
- Keep blocking calls off runtime workers when they can stall other tasks. For Tokio,
  `spawn_blocking` fits bounded-duration blocking operations. A dedicated thread can fit a
  long-lived blocking loop. For CPU-heavy jobs, limit admission before submitting work. Once a
  blocking closure starts, aborting its task cannot stop it. Keep any permit protecting the work
  in the closure until it finishes.
- An `async fn` in a trait returns a future with no `Send` bound. For callers that spawn,
  declare `fn run(&self) -> impl Future<Output = T> + Send`.

## Cancellation and shutdown

- A future can be dropped before its first poll or while suspended. An `.await` that is
  immediately ready can continue in the same poll. Tokio's `abort` requests cancellation.
  Await the handle when another operation depends on the task having ended.
- For an operation with partial effects, identify what has already been transferred or
  committed and what a retry would do. A timeout waiting for a reply may leave a remote
  operation running. If accepted work must survive loss of the requester, give it an owner
  with the necessary lifetime and durability.
- In a Tokio `select!` loop, a losing branch can lose progress. `mpsc::Receiver::recv` is
  cancellation safe. `read_exact` can already have consumed bytes. When the operation needs
  to resume, retain its future across iterations or track progress explicitly.
- A dropped Tokio `JoinHandle` detaches its task and loses its panic, which the handle would
  return as a `JoinError`. Dropping a `JoinSet` aborts the tasks it tracks. Choose ownership
  and shutdown sequencing according to which work may be cancelled, which work must drain, and
  when its dependencies may be released. Account for blocking work that outlives a shutdown
  deadline.
- `Drop` cannot await. Put cleanup that must in an async method the owner calls.

## Locks, ordering and time

- The lock rules in [Threads and shared state](concurrency.md#locks) apply to tasks. A
  standard mutex suits a short update with no `.await`. A standard guard alive at an `.await`
  makes the future `!Send`. End the guard with a block or a single statement. `drop(guard)`
  does not satisfy the `Send` check.
- If a shared connection allows only one outstanding request, keep exclusive access from
  sending the request through reading its reply. A Tokio mutex guard can span both awaits.
  A task that owns the connection and accepts requests over a channel can also serialize the
  exchange. If cancellation interrupts a send or a pending reply, recover the protocol state
  before reuse. This may require draining a reply or discarding the connection.
- A semaphore acquired inside each of an unlimited number of spawned tasks limits active work
  while still allowing an unlimited backlog. Acquire the permit before spawning.
- Choose deadlines for the operation being promised. A per-request deadline, an idle timeout
  on a stream and explicit shutdown of a long-lived subscription serve different needs.
  For periodic tasks, decide whether missed ticks should catch up, skip or delay.

## Testing

Use synchronization or a controlled clock to reach the relevant state. With Tokio's `test-util`
feature, `#[tokio::test(start_paused = true)]` makes `sleep` and `timeout` advance instantly
and in order. `#[tokio::test]` runs on one thread unless given `flavor = "multi_thread"`.

For a cancellation guarantee, drive the operation to the handoff or pending reply, cancel the
requester, and check the resulting state. For a shared connection, check that the next
requester receives its own reply even if the previous requester left early.
