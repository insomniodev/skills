# Concurrency

## Starting and stopping

The usual shapes for starting work and waiting for it:

| Need | Use |
| --- | --- |
| Run several calls and wait for all | `sync.WaitGroup` with `wg.Go(f)` |
| The same, stopping at the first error | `errgroup.Group` from `golang.org/x/sync`, with `errgroup.WithContext` |
| The same, at most n at a time | `g.SetLimit(n)`, or a buffered channel used as a semaphore |
| One long-lived worker owned by a value | A constructor that starts it and a `Close` that stops it and waits |

A worker owned by a value:

```go
type Cache struct {
	stop chan struct{} // closed by Close
	done chan struct{} // closed when the worker has returned
	once sync.Once
}

func (c *Cache) run(every time.Duration) {
	defer close(c.done)
	t := time.NewTicker(every)
	defer t.Stop()
	for {
		select {
		case <-t.C:
			c.evict()
		case <-c.stop:
			return
		}
	}
}

func (c *Cache) Close() error {
	c.once.Do(func() { close(c.stop) })
	<-c.done
	return nil
}
```

- The `sync.Once` is there because closing a closed channel panics, and callers do call
  `Close` twice: once in a `defer` and once on the error path.
- `Close` waits for the worker. A caller that goes on to read or save the state the worker
  touched needs it to have stopped.
- Decide what the other methods do after `Close`, and say so in the doc comment.
- A library never starts a goroutine the caller cannot stop. If it has no natural owner, take
  a `context.Context` and return when it is done.

## Context

- Pass `ctx` down and do not store it in a struct. An exception is a value that is itself one
  operation, such as a request.
- Call the `cancel` function on every path, normally with `defer`. `go vet` reports the
  obvious misses.
- Wait for cancellation and the work together:

  ```go
  t := time.NewTimer(d)
  defer t.Stop()
  select {
  case <-t.C:
  case <-ctx.Done():
      return ctx.Err()
  }
  ```

- Return `ctx.Err()`, or an error that wraps it, so callers can match `context.Canceled` and
  `context.DeadlineExceeded`. When the caller also needs the reason the work was still
  running, join the two: `errors.Join(ctx.Err(), lastErr)`.
- Check `ctx.Err()` at the top of a loop that does not block, and before starting an attempt
  that is expensive or has side effects.
- For cleanup after cancellation, derive a context that outlives it and give it its own
  limit: `context.WithTimeout(context.WithoutCancel(ctx), 10*time.Second)`. Every call on the
  cancelled one fails at once.
- Context values carry request-scoped data across API boundaries, under an unexported key
  type. They are not a way to pass optional parameters.

## Shared state

- Put a mutex directly above the fields it guards and name the relation in a comment.
- Hold a lock for memory operations only. Copy what is needed, unlock, then do I/O or call
  back into code the type does not own.
- Use `sync.RWMutex` only when a profile shows readers contending. Use the typed atomics,
  `atomic.Int64`, `atomic.Bool` and `atomic.Pointer[T]`, for a single value that is read
  often.
- `sync.OnceFunc`, `sync.OnceValue` and `sync.OnceValues` wrap a function so it runs once.
  They suit lazy initialisation and a release function that must be safe to call again.
- Giving each worker its own state, merged at the end, removes the lock.

## Channels

- The sender closes, once, and only when receivers need to learn there is no more. With
  several senders, a separate `done` channel or a context signals the stop.
- A nil channel blocks forever, which disables a `select` case: set the channel variable to
  nil when its case should stop firing.
- A send to a consumer that may be slow needs a decision. Block and apply back-pressure, drop
  with a `default` case and count the drops, or buffer with a stated bound. An event that must
  not be lost cannot take the dropping path.
- A goroutine blocked on a send or receive that nothing will complete is leaked. Check every
  early return in the receiver for senders it leaves behind. A buffer of one per sender, or a
  `select` on `ctx.Done()`, lets them finish.

## Order and determinism

- Results from concurrent work arrive in completion order. When positions carry meaning, write
  each result to its own index of a slice sized up front. That needs no lock.
- Offer a way to run the same code on one goroutine, by a limit of one or an option. A failure
  that survives it is not a race, and the run is repeatable under a debugger.

## Checking

- To make goroutines overlap in a test under `-race`, call the methods from several
  goroutines while the background work runs on a short interval.
- Check for leaked goroutines by starting and stopping the value many times and comparing
  `runtime.NumGoroutine()` before and after, with a short poll for the count to settle.
- Test timeouts, tickers and backoff under fake time. See [Testing](testing.md).
