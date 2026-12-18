// Lambda VM prove map: from `cli prove` to the code of each step, at v0.3.1.

#let commit = "ce87e2ad3caed62b41856b29cf10cc611e6fdacc"
#let repo = "https://github.com/3MI-Labs/lambda_vm/"

// A link to `path` (at `line`, if given) at the pinned commit.
#let src(path, line: none, name: none) = {
  let kind = if path.ends-with("/") { "tree/" } else { "blob/" }
  let anchor = if line == none { "" } else { "#L" + str(line) }
  let file = if path.ends-with("/") { path } else { path.split("/").last() }
  let shown = if line == none { file } else { file + ":" + str(line) }
  let body = if name == none { raw(shown) } else {
    raw(shown) + [ ] + raw(name)
  }
  link(repo + kind + commit + "/" + path + anchor, body)
}

// A list of code references: pairs of (reference, description).
#let refs(..rows) = table(
  columns: (2fr, 3fr),
  stroke: (x, y) => (bottom: 0.5pt + luma(200)),
  inset: (x: 0pt, y: 6pt),
  column-gutter: 1em,
  ..rows.pos().flatten(),
)

#let accent = rgb("#c2185b")
#let support = rgb("#8f7aa8")

#set document(title: "Lambda VM prove map")
#set page(paper: "a4", margin: 2.2cm, numbering: "1")
#set text(
  size: 10.5pt,
  lang: "en",
  region: "gb",
)
#set par(justify: false, leading: 0.65em)
#show raw: set text(size: 9pt)
#show link: set text(fill: accent)
#show heading.where(level: 1): set text(size: 22pt, weight: "light")
#show heading.where(level: 2): set text(size: 14pt, weight: "medium")
#show heading.where(level: 3): set text(size: 11pt, fill: accent)
// Only the stages are numbered, from 0.
#show heading.where(level: 2): set heading(numbering: (_, k) => str(k - 1))

= Lambda VM prove map

This document maps `cli prove` to the code for each step, at `v0.3.1` (commit `ce87e2ad3`).
Use it as a route through the code; at each stop, read the module doc for the detail.
Erik's #link(
  "concept_mapping.md",
)[concept mapping] follows the `--topology` path and gives more detail on the trace builder and the WHIR commitment.

=== The recursion verifier is not a RISC-V guest

Rust code writes the verifier as a program for the LFM (Lambda Field Machine).
An LFM program is straight-line: it has no program counter and no branches.
Rust loops unroll when the code writes the program.
The proof under verification is not part of the program.
The program reads the proof as its witness; the code calls this witness the "arena".

=== The base proof and level 1 run at the same time

The level-1 program comes from the base statement and the commitment roots, not from the full proof.
Thus the driver writes and starts the level-1 program during the base proof.
Phase B of the base proof opens one group at a time.
Each opened group goes to the level-1 execution immediately.

=== Each level is a WHIR proof from the same prover

The LFM tables go through the same `multilinear_block` code as the base tables.
The code calls this a W-LFM proof, with BLAKE3 as the hash.
The default chain has two levels.
Level 1 verifies the base proof, and level 2 verifies level 1.

#let bar(start, width, colour) = box(
  width: 100%,
  height: 0.9em,
  fill: luma(235),
  radius: 2pt,
  place(dx: start * 100%, box(
    width: width * 100%,
    height: 0.9em,
    fill: colour,
    radius: 2pt,
  )),
)

#figure(
  grid(
    columns: (11em, 1fr),
    row-gutter: 0.55em,
    column-gutter: 1em,
    align: (left + horizon, horizon),
    grid.cell(colspan: 2, text(fill: support, weight: "medium")[Base proof]),
    [Execute the ELF], bar(0, 0.28, support),
    [Build trace tables], bar(0.03, 0.29, support),
    [Phase A: commit groups], bar(0.08, 0.30, support),
    [Phase B: argue and open], bar(0.40, 0.30, support),
    grid.cell(colspan: 2, text(fill: accent, weight: "medium")[Recursion]),
    [Plan, write level 1], bar(0.38, 0.08, accent),
    [Execute level 1], bar(0.44, 0.28, accent),
    [Fill, prove level 1], bar(0.72, 0.14, accent),
    [Level 2, then the file], bar(0.86, 0.14, accent),
  ),
  caption: [
    The order and the overlap of the steps.
    The bars do not show measured times.
  ],
)

== The CLI sends `prove` to one driver function

#refs(
  (
    src("bin/cli/src/main.rs", line: 188, name: "Prove"),
    [The clap definition of the command.],
  ),
  (
    src("bin/cli/src/main.rs", line: 576),
    [Without `--topology`, the match sends the command to `cmd_prove_block_levels` (`:687`).],
  ),
  (
    src("bin/cli/src/main.rs", line: 1095, name: "prove_block_to"),
    [Calls the prover, then writes the output file.],
  ),
  (
    src(
      "prover/src/lfm/levels.rs",
      line: 4429,
      name: "prove_blake3_block_compression",
    ),
    [Sets the default format, then calls `prove_block_levels_format` (`:4608`).],
  ),
  (
    src(
      "prover/src/lfm/levels.rs",
      line: 4640,
      name: "prove_block_levels_program",
    ),
    [The driver.
      All the steps below start from this function.],
  ),
)

The driver also has much code for threads, GPU memory and timing.
On a first read, follow the `prove_*`, `emit_*`, `execute*` and `fill` calls, and skip the remainder.

== The executor runs the ELF and records one log for each instruction

#refs(
  (
    src("executor/src/elf.rs", line: 285, name: "Elf::load"),
    [Reads the ELF segments.],
  ),
  (
    src("executor/src/vm/engine.rs", line: 71, name: "Engine::new"),
    [Selects the reference `Executor` or the `FastExecutor`.
      The block prover uses the fast engine by default.],
  ),
  (
    src("executor/src/vm/execution.rs", line: 62, name: "Executor::new"),
    [Loads the program and the private input.
      The guest reads the input with `get_private_input()`.],
  ),
  (
    src("executor/src/vm/execution.rs", line: 163, name: "resume_with_limit"),
    [Runs one window of instructions.
      Each instruction gives one `Log` (`logs.rs:28`).],
  ),
  (
    src("prover/src/block_whir.rs", line: 9213),
    [The base prover starts the engine on a thread of its own.],
  ),
)

== The trace builder changes the logs into trace tables

#refs(
  (
    src(
      "prover/src/tables/trace_builder/windowed.rs",
      line: 236,
      name: "WindowedTraceBuilder",
    ),
    [Collects the logs window by window and makes the tables.],
  ),
  (
    src("prover/src/tables/"),
    [One file for each table: `cpu.rs`, `decode.rs`, `page_w.rs`, `memw_w.rs`, `keccak_rnd.rs` and more.],
  ),
  (
    src("prover/src/lib.rs", line: 413, name: "VmAirs"),
    [The set of AIRs for the base VM.
      `new_at` (`:906`) makes the set at the stated table heights.],
  ),
)

== The base prover commits all groups, then proves each group on a transcript fork

#refs(
  (
    src("prover/src/block_whir.rs", line: 4787, name: "prove_block_whir_inner"),
    [Calls `prove_streamed` (`:8473`), then `prove_streamed_on_host` (`:8561`).
      This is the production path; it builds the tables during phase A.],
  ),
  (
    src(
      "prover/src/block_whir.rs",
      line: 5098,
      name: "prove_traces_with_cluster",
    ),
    [The same steps without the stream, and easier to read: groups, statement, phase A, then phase B at `:5303`.],
  ),
  (
    src("crypto/stark/src/multilinear_block.rs", line: 1),
    [The module doc.
      Read it first for phases A and B.],
  ),
  (
    src(
      "crypto/stark/src/multilinear_block.rs",
      line: 123,
      name: "block_groups",
    ),
    [Divides the tables into groups.
      The prover and the verifier both call it.],
  ),
  (
    src(
      "crypto/stark/src/multilinear_block.rs",
      line: 2948,
      name: "commit_groups",
    ),
    [Phase A.
      Commits each group and keeps only its root and the top of its tree.],
  ),
  (
    src(
      "crypto/stark/src/multilinear_block.rs",
      line: 1237,
      name: "absorb_roots_answers_and_challenge",
    ),
    [Puts all roots into the transcript, then draws $(z, alpha, beta)$ one time for the full block.],
  ),
  (
    src(
      "crypto/stark/src/multilinear_block.rs",
      line: 4451,
      name: "block_prove_on_forks",
    ),
    [Phase B.
      Argues and opens each group on its own fork of the transcript.],
  ),
  (
    src("crypto/stark/src/multilinear_table.rs", line: 1333, name: "prove"),
    [The argument for one table.],
  ),
  (
    src("crypto/multilinear/src/"),
    [The primitives: `zerocheck.rs`, `gkr.rs`, `logup.rs`, `sumcheck.rs`; the opening in `stacked_eval.rs:1202`; WHIR in `whir.rs`, `whir_commit.rs` and `whir_chain.rs`.],
  ),
  (
    src(
      "prover/src/block_whir/verifier.rs",
      line: 432,
      name: "verify_block_whir",
    ),
    [The host verifier.
      It shows clearly what the in-guest verifier must do.],
  ),
)

== Level 1: Rust code writes the base verifier as an LFM program

#refs(
  (
    src("prover/src/lfm/whir_block.rs", line: 324, name: "WhirBlockPlan"),
    [The data that the verifier needs.
      It comes only from the ELF and the statement, never from the proof.],
  ),
  (
    src("prover/src/lfm/levels.rs", line: 400, name: "level_plan_with"),
    [Makes the plan.],
  ),
  (
    src(
      "prover/src/lfm/whir_block.rs",
      line: 1552,
      name: "closed_block_program_marked_timed",
    ),
    [Writes and compiles the level-1 program.],
  ),
  (
    src("prover/src/lfm/whir_block.rs", line: 3285, name: "emit_leaf_over"),
    [Writes the full base verifier as LFM instructions.],
  ),
  (
    src("prover/src/lfm/builder.rs"),
    [With `edsl.rs`: the API that writes the instructions (transcript, Merkle and hash helpers).],
  ),
  (
    src("prover/src/lfm/whir_chain.rs"),
    [The WHIR verifier as LFM code.
      Most of the cost of a level is here.],
  ),
  (
    src("prover/src/lfm/compiler.rs", line: 373, name: "compile"),
    [Compiles the program (`compile_parallel` at `:469`).
      Then `validator.rs:88` `validate` checks it.],
  ),
  (
    src("prover/src/lfm/levels.rs", line: 4887),
    [The driver writes the program here, on the level-1 thread, during the base proof.],
  ),
)

== Level 1: the LFM executes the program, then the W-LFM prover proves it

#refs(
  (
    src("prover/src/lfm/executor.rs", line: 1068, name: "StreamedExecution"),
    [Receives the base proof one group at a time through `land_piece` (`:1554`).
      The driver starts it at `levels.rs:5004`.],
  ),
  (
    src("prover/src/lfm/executor.rs", line: 872, name: "execute"),
    [The same execution without the stream.],
  ),
  (
    src("prover/src/lfm/proof.rs", line: 183, name: "lfm_fill_executed_parts"),
    [Fills the chip tables from the execution.
      The driver calls it at `levels.rs:5157`.],
  ),
  (
    src("prover/src/lfm/chips.rs"),
    [With `airs.rs`: the LFM chips and their constraints.
      The chip set is fixed; only the heights change.],
  ),
  (
    src(
      "prover/src/lfm/wlfm.rs",
      line: 3710,
      name: "prove_wlfm_traces_observed",
    ),
    [Proves the level with the `multilinear_block` code of stage 3.
      The driver calls it at `levels.rs:5558`.],
  ),
)

== Level 2 verifies level 1, and the CLI writes the file

#refs(
  (
    src("prover/src/lfm/wlfm_leg.rs"),
    [The LFM verifier of a W-LFM proof (the "W-leg").],
  ),
  (
    src("prover/src/lfm/wlfm_leg.rs", line: 682, name: "wlfm_leg_arena"),
    [Changes the level-1 proof into the level-2 witness.],
  ),
  (
    src("prover/src/lfm/levels.rs", line: 2611, name: "child_of_build"),
    [Connects level $k + 1$ to level $k$.],
  ),
  (
    src("prover/src/lfm/wlfm.rs", line: 4276, name: "execute_and_fill"),
    [Executes and fills the next level (`levels.rs:5705`).
      The driver proves it at `levels.rs:5774`.],
  ),
  (
    src("prover/src/lfm/levels.rs", line: 119, name: "LevelStop::DEFAULT"),
    [Sets two levels.
      The other compression settings add a "wrap" level (`last_level.rs:116`).],
  ),
  (
    src(
      "prover/src/lfm/levels_file.rs",
      line: 333,
      name: "verify_compression_ethrex",
    ),
    [Verifies the output file.],
  ),
  (src("prover/src/lfm/SOUNDNESS.md"), [The soundness argument for the LFM.]),
)

// The sections after the stages are not numbered.
#show heading.where(level: 2): set heading(numbering: none)

== `prove --topology` takes a different route to the same code

With `--topology`, #src(
  "bin/cli/src/main.rs",
  line: 537,
) sends the command to `cluster_runner::prove`.
This path divides the base into ranges over several machines.
Each range has its own level-1 "leaf" program, and a level-2 "join" program combines them (`lfm/cluster_levels.rs`, `block_whir/cluster/tcp.rs`).

Below the entry point, the two paths use the same executor, trace builder, `multilinear_block` code and W-LFM prover.
If the cluster run gives no leaf map, `prove_cluster_attempt` calls `prove_one_range`.
That function calls `prove_block_levels_program` (#src(
  "prover/src/lfm/cluster_levels.rs",
  line: 2748,
)), which is the driver of stage 0.

== How to find more

+ Start at the `match` on `Commands` in `main.rs`.
  Follow each call into the `prover` crate.
+ Read the `//!`
  module doc of each file first.
  Items with a ★ are the main entry points.
+ Run `cli prove … --time`.
  The output labels (`BLOCK PHASES: execute · build · prep · A · B` and `BLOCK LEVEL k: execute · fill · prove`) agree with the stages above; search the code for them.

#v(1em)
#text(size: 9pt, fill: luma(110))[
  (Claude generated based on the codebase at `v0.3.1`, commit `ce87e2ad3`.
  The links were checked against that commit; the prover was not run.)
]
