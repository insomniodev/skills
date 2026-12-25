---
name: zig
description: Zig source and build files (`.zig`, `build.zig`, `build.zig.zon`). Use when writing, testing, reviewing or migrating Zig code, or when changing how a Zig project builds.
---

# Writing Zig

Verified against Zig 0.17.1. Run `zig version` first. Where the installed compiler differs, disregard any version-specific point below that it contradicts.

Trust, in this order:

1. The compiler and the behaviour of the built program.
2. The standard library source of the installed compiler (`zig env` prints `std_dir`).
3. This skill.
4. What you remember about Zig.

## Removed in Zig 0.17, with replacements

- `a ** n` (array multiplication). The compiler reports it as `binary operator '*' has whitespace on one side, but not the other`. Repeat one element with `@splat` and a result type:

  ```zig
  const pad: [300]u8 = @splat('x');
  const line: []const u8 = "a" ++ @as([3]u8, @splat('b')) ++ "c";
  ```

- `@cImport`. Translate the header in `build.zig` and import the result as a module, then use `const c = @import("c");` in the source:

  ```zig
  const translate_c = b.addTranslateC(.{
      .root_source_file = b.path("vendor/lib.h"),
      .target = target,
      .optimize = optimize,
  });
  mod.addImport("c", translate_c.createModule());
  ```

- `b.args` in `std.Build`. To forward the arguments after `zig build run --`, call `run_cmd.addPassthruArgs();` on the run step.
- `allocator.dupeZ(u8, s)`. Use `allocator.dupeSentinel(u8, s, 0)`.

## Before you finish

Run `scripts/check.sh` from this skill's directory, with the project root as the working directory. It checks formatting, runs `zig build test` and prints warnings. Fix what it reports and run it again, until it passes or you have found a blocker that is not yours to fix.
