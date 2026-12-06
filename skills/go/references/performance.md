# Performance

Measure first, change one thing, measure again, and prove the behaviour did not move. A faster
function that returns something different is a bug, and the cases that differ are usually the
ones the existing tests leave out.

## Before changing anything

1. Write a benchmark on realistic input if there is none. See [Testing](testing.md) for its
   shape. Benchmark the exported entry point as well as any inner function.
2. Record the baseline several times, into a scratch directory `d` outside the repository:
   `go test -run '^$' -bench BenchmarkParse -benchmem -count=10 ./pkg > "$d/old.txt"`.
3. Pin the behaviour. List what the function promises, including error values and the edges
   in its documentation, and extend the tests to each. Keep a copy of the current
   implementation in a `_test.go` file as the reference for a differential test.
4. Take a profile to see where the time and allocations go:

   ```sh
   go test -run '^$' -bench BenchmarkParse -cpuprofile cpu.out -memprofile mem.out \
       -outputdir "$d" -o "$d/pkg.test" ./pkg
   go tool pprof -top "$d/cpu.out"
   go tool pprof -sample_index=alloc_space -top "$d/mem.out"
   ```

   Without `-outputdir` and `-o`, the profiles and a `pkg.test` binary are left in the working
   directory. `-list FuncName` shows the cost per line.

## Comparing

Run the same benchmark the same way into `new.txt` and compare with
`benchstat "$d/old.txt" "$d/new.txt"`, from `golang.org/x/perf/cmd/benchstat`. It reports the
change and whether it is distinguishable from noise. Without it, compare medians of the
repeated runs by hand. One run each proves nothing, and neither does a comparison across
machines. On a machine busy with other work, wall-clock time is noise: interleave the old and
new runs, and rely on allocations, which do not vary.

Report ns/op, B/op and allocs/op before and after, the command, and the input used.

## Where the cost usually is

- Work repeated per call or per item that could be done once: compiling a `regexp`, building
  a lookup map or a `strings.Replacer`, parsing a template. Hoist it to a package variable or
  a `sync.OnceValue`.
- Allocation per item. Give slices and maps their size, `make([]T, 0, n)`. Grow a
  `strings.Builder` or `bytes.Buffer` and reuse it. Append with `strconv.AppendInt` and
  `fmt.Appendf` in place of `fmt.Sprintf`. Convert between `string` and `[]byte` once, at the
  edge.
- Reading everything before processing. Stream with `bufio.Reader` or `bufio.Scanner` in
  place of `io.ReadAll` followed by a split. Check the line-length limit in
  [Programs and services](programs.md).
- A general mechanism where a specific one will do: `regexp` for a fixed layout, reflection
  or `fmt.Sscanf` for a known shape, `strings.Split` when `strings.Cut` or an index loop finds
  the one separator.
- Values that escape to the heap. `go build -gcflags=-m ./pkg` prints the compiler's
  decisions. A pointer stored in an interface or captured by a closure that outlives the call
  escapes.
- `sync.Pool` suits a large buffer reused across requests. Reset the object on `Put`. It does
  not help with small or short-lived values.

Keep an optimisation that the benchmark shows. Revert one it does not, because it costs
readability for nothing. `unsafe` conversions are not worth their risk outside a measured hot
path with a written argument for why they are sound.

## Keeping the result

- A test with `testing.AllocsPerRun` pins an allocation count that matters, so a later change
  cannot bring the allocations back unnoticed.
- `go test -run '^$' -bench . -benchtime=1x ./...` runs every benchmark once. In CI it keeps
  them compiling and working without measuring anything.
- A profile from production named `default.pgo` in the main package's directory turns on
  profile-guided optimisation for `go build`.
