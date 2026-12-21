# Concept mapping
With the intent to understand the structure of the repository, 
this file attempts to map concepts to certain files and/or functions.

The current state of this document lists "stack traces" from the starting point of execution (the CLI's `main`)
to (what I believe to be) points in the execution where crucial cryptographic operations are performed.

Notes:
- Most links reference to where in the stack that function is _called_, and NOT where the called function is _defined_.
  The choice for this style of referencing was made, as this seems to yield the most information. 
  Furthermore, note that finding the function definition is typically one click away in most editors 
  (or just click on the next link down in the stack trace).
- the links include line numbers, which not every editor seems to understand. VSCode does, but RustRover does not.
- the stack traces go pretty deep; you might get more mileage out of this document by looking at the raw file,
  rather than a preview/rendering.
- function names preceded by [W] indicate that these functions are "wrapper" function, i.e., their sole purpose
  is calling the next function. They often set some default values, reorganize data to fit the signature
  of the function they're calling, or deal with time/performance logging.
  To reduce indentation depth, any function called by a wrapper function is often NOT indented.

## From CLI to proof
Stack trace from CLI to (what I believe to be) the proving core function.
- [`cli::main`](../../bin/cli/src/main.rs#L456)
  - PROVE W/ RECURSION 
    - [W] [`cluster_runner::prove`](../../bin/cli/src/main.rs#L537)
    - [`::prove_runs`](../../prover/src/cluster_runner.rs#L330)
      - [W] [`cluster_levels::prove_cluster_block_compression_unchecked`](../../prover/src/cluster_runner.rs#L509) (sets `ClusterGuest::OneShot(elf)`)
      - [`::prove_cluster_attempt`](../../prover/src/lfm/cluster_levels.rs#L2593)
        - [`cluster_tcp::prove_range_levels`](../../prover/src/lfm/cluster_levels.rs#L2617)
          - [legacy] load Elf from disk since `OneShot`
          - [W] [`::prove_ranges_as`](../../prover/src/block_whir/cluster/tcp.rs#L3826)
          - [`::prove_ranges_with`](../../prover/src/block_whir/cluster/tcp.rs#L3866)
            - [W] [`range::build`](../../prover/src/block_whir/cluster/tcp.rs#L4236) <- builds tables
            - [`prove_streamed_on_host`](../../prover/src/block_whir/cluster/range.rs#L1318)
              - [`engine::resume_owned`](../../prover/src/block_whir.rs#L9404)
                - [`::resume_owned`](../../executor/src/vm/engine.rs#L135)
                  - [`::resume_with_limit`](../../executor/src/vm/execution.rs#L206)
                    - [`::step`](../../executor/src/vm/execution.rs#L171)
                      - execute a single instruction, producing a `Log`
              - [W] [`parallel::walk_windows_with`](../../prover/src/block_whir.rs#L9677)
              - [`walk_numbered`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L810)
                - [`WindowWalker::walk_and_check`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L974)
                  - [`::walk`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L598)
                    - [`::walk_record`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L427)
                      - [`::walk_window`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L345)
                        - see below
                    - [`::walk_window`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L427)
                      - [`collect_cpu_ops_checked_into`](../../prover/src/tables/trace_builder/windowed.rs#L2562)
                        - transforms `Vec<Log>` into `Vec<CpuOperation>`
                      - [W] [`collect_window_ops_into`](../../prover/src/tables/trace_builder/windowed.rs#L2575)
                      - [`walk_cpu_ops`](../../prover/src/tables/trace_builder.rs#L2385)
                        - [`collect_<ecall>_ops`]
                          - ???
                - [`absorb`](../../prover/src/tables/trace_builder/windowed/parallel.rs#L1050) <- this is a callback defined here:
                - = [`absorb`](../../prover/src/block_whir.rs#L9701)
                  - [`route_ops_into`](../../prover/src/tables/trace_builder/windowed.rs#L3179)
                    - [`route_cpu_ops_into`](../../prover/src/tables/trace_builder.rs#L7586)
                      - [`route_*`]
                        - [`*Operation::new`]
                          - create CPU operation object
              - [W] [`WindowedTraceBuilder::finish_range_with_bitwise`](../../prover/src/block_whir.rs#L10062) 
              - [`FinishPlan::emit_all_with_bitwise`](../../prover/src/tables/trace_builder/windowed.rs#L1464)  <- builds `Traces`, a collection of `TraceTable`s for the various chips (cpu, mul, dvrm, etc.)
                - [W] [`chunk_and_generate_segmented`](../../prover/src/tables/trace_builder/finish.rs#L1711)
                - [W] [`chunk_and_generate_ranges`](../../prover/src/tables/trace_builder.rs#L7250)
                - [`generate`](../../prover/src/tables/trace_builder.rs#L7294)
                  - = [W] [`packed_by`](../../prover/src/tables/trace_builder/finish.rs#L1717)
                  - [`generate`](../../prover/src/tables/trace_builder.rs#L6772)
                    - = [`shift::generate_shift_trace_as`](../../prover/src/tables/trace_builder/finish.rs#L1717)
            - [`::prove_as`](../../prover/src/block_whir/cluster/tcp.rs#L4403)
              - [`tcp::prepared_stacks`](../../prover/src/block_whir/cluster/tcp.rs#L1412)
                - first to receive program
                - [`block_whir::verifier::block_frame_laps`](../../prover/src/block_whir/cluster/tcp.rs#L1271)
                  - [`block_airs`](../../prover/src/block_whir/verifier.rs#L202)
                    - [`VmAirs::new_at`](../../prover/src/lib.rs#L581)
                      - builds AIRs for the "baseVM": `lt`, `shift`, `decode`, `mul`, `dvrm`, etc.
                    - keccak, ecdas and bitwise stuff
                - [`block_whir::prepared_tables`](../../prover/src/block_whir/cluster/tcp.rs#L1279)
                  - [`prepared_table_list`](../../prover/src/block_whir.rs#L3842)
                    - produced `PreparedColumns"
                - [`block_whir::group_stacks`](../../prover/src/block_whir/cluster/tcp.rs#L1278)
                  - combines `PreparedColumns` and `group` indices into `GroupStack`s
              - [`cluster_levels::cluster_plan_from`](../../prover/src/block_whir/cluster/tcp.rs#L1741)
                - second to receive program
              - [`tcp::commit_prepared`](../../prover/src/block_whir/cluster/tcp.rs#L1451)
                - [W] [`::commit_groups`](../../prover/src/block_whir/cluster/tcp.rs#L1292)
                - [W] [`::commit_group`](../../prover/src/block_whir.rs#L4063)
                - [W] [`::commit_group_where`](../../prover/src/block_whir.rs#L3923)
                - [`GroupStack::commit`](../../prover/src/block_whir.rs#L3951)
                  - [W] [`StackedCommitment::commit`](../../prover/src/block_whir.rs#L4040)
                  - [W] [`::commit_mapped`](../../crypto/multilinear/src/stacked_eval.rs#L324)
                  - [W] [`::commit_signalled`](../../crypto/multilinear/src/stacked_eval.rs#L340)
                  - [`StackedCommitment::commit_inner`](../../crypto/multilinear/src/stacked_eval.rs#L354)
                    - See [Common commitment trace](#common-commitment-trace)
              - [`::open_levels`](../../prover/src/block_whir/cluster/tcp.rs#L1754)
                - [`build_join_from_artifacts`](../../prover/src/block_whir/cluster/tcp.rs#L2166)
                  - Q: what is a "join" (seems to be a noun)? 
                  - [`leaves_in_order`] 
                  - [`cluster_levels::build_early_join`](../../prover/src/block_whir/cluster/tcp.rs#L2095)
                    - [`join_builder`]
                      - [`bind_and_publish`]
                    - [`builder.finish()`] <- creates an `LfmProgram`
                    - [`compiler::compile`]
                - [`cluster_levels::prove_closed_leaf`](../../prover/src/block_whir/cluster/tcp.rs#L2185)
                  - [`LeafPreBuild::prove`](../../prover/src/lfm/cluster_levels.rs#L909): produces a `WlfmChild` (?)
                    - [`levels::with_range_leaf_memory`](../../prover/src/lfm/cluster_levels.rs#L545)
                      - [`prove()`](../../prover/src/lfm/levels.rs#L1848) <- callback. Corresponds to below
                        - [`lfm::levels::commit_level_staged`](../../prover/src/lfm/cluster_levels.rs#L546)
                          - ???
                        - [`prove(&level)`](../../prover/src/lfm/cluster_levels.rs#L552) <- callback. Corresponds to below
                          - [`prove(level)`](../../prover/src/lfm/cluster_levels.rs#L910) <- callback. Corresponds to below
                            - [`LeafArena::prove`](../../prover/src/block_whir/cluster/tcp.rs#L2186)
                              - [`lfm::cluster_levels::prove_level_staged`]()
                              - [`lfm::cluster_levels::prove_filled_level`]()
                  - [`wlfm_leg_arena`](../../prover/src/lfm/cluster_levels.rs#L912)
                  - [W] [`::prove_join_program`](../../prover/src/lfm/cluster_levels.rs#L913)
                  - [`::prove_level_staged`](../../prover/src/lfm/cluster_levels.rs#L2275)
                    - [`wlfm::execute_and_fill`](../../prover/src/lfm/cluster_levels.rs#L447)
                      - [W] [`executor::execute`](../../prover/src/lfm/wlfm.rs#L4282) (sets `schedule=default(), merge=1`)
                      - [`::execute_inner`](../../prover/src/lfm/executor.rs#L876)
                        - NOTE: this is _LFM_ execution of an LFM program...
                        - if serial:
                          - [`step`](../../prover/src/lfm/executor.rs#L977)
                        - else:
                          - [`run_levels`](../../prover/src/lfm/executor.rs#L986)
                      - [`lfm::proof::lfm_fill_executed_holding`](../../prover/src/lfm/wlfm.rs#L4284)
                        - ???
                    - [W] [`lfm::cluster_levels::prove_filled_level`](../../prover/src/lfm/cluster_levels.rs#L449)
                    - [W] [`::prove_filled_level_observed`](../../prover/src/lfm/cluster_levels.rs#L466)
                    - [W] [`wlfm::prove_wlfm_traces_observed`](../../prover/src/lfm/cluster_levels.rs#L477)
                    - [`::prove_traces_under`](../../prover/src/lfm/wlfm.rs#L3721) (<-- seems to be the "core" proving function)
                      - [`absorb_wlfm_statement_for(&mut transcript...)`](../../prover/src/lfm/wlfm.rs#L4053)
                      - [`BlockCommitted::commit_level_indexed`](../../prover/src/lfm/wlfm.rs#L4112)
                        - [`commit_indexed`](../../crypto/stark/src/multilinear_block.rs#L2881)
                          - with `commit:` [`::commit_groups_with`](../../crypto/stark/src/multilinear_block.rs#L2886)
                          - ...
                      - [W?] [`BlockCommitted::commit_on_lanes`](../../prover/src/lfm/wlfm.rs#L4124)
                        - [`::commit_groups_with`](../../crypto/stark/src/multilinear_block.rs#L?)
                          - (cont. below)
                      - [W] [`BlockCommitted::commit`](../../prover/src/lfm/wlfm.rs#L4135)
                      - [W] [`::commit_streamed`](../../crypto/stark/src/multilinear_block.rs#L2808)
                      - [W] [`::commit_groups`](../../crypto/stark/src/multilinear_block.rs#L2827) (sets `mem=None, spill=None`)
                      - [W] [`::commit_groups_logged`](../../crypto/stark/src/multilinear_block.rs#L2958) (sets `prove=default(), local=None`)
                      - [W] [`::commit_groups_probed`](../../crypto/stark/src/multilinear_block.rs#L2983)
                      - [`::commit_indexed_probed`](../../crypto/stark/src/multilinear_block.rs#L3027)
                        - [`::commit_groups_with`](../../crypto/stark/src/multilinear_block.rs#L3061) (using an existing lane)
                          - [`::commit_groups_with`](../../crypto/stark/src/multilinear_block.rs#L3078) (using a newly spawned lane)
                          - [`::commit_and_retire`](../../crypto/stark/src/multilinear_block.rs#L3372)
                            - [`StackedCommitment::commit_to_retire`](../../crypto/stark/src/multilinear_block.rs#L4130)
                                - [`::commit_inner`](../../crypto/multilinear/src/stacked_eval.rs#L368)
                                    - See [Common commitment trace](#common-commitment-trace)
                      - [W] [`::block_prove_on_forks_observed`](../../prover/src/lfm/wlfm.rs#L4202) (sets `order=[0,1,2,...], reorder=None`)
                        - [`::block_prove_in_order`](../../crypto/stark/src/multilinear_block.rs#L4539)
                          - (cont. below)
                      - [W] [`::block_prove_in_order`](../../prover/src/lfm/wlfm.rs#L4217) (sets `replica_challenges=None, replica_card=None, tail=None`)
                          - [`::block_prove_with_front`](../../crypto/stark/src/multilinear_block.rs#L5678) <- this function is huge (~1500 LoC)
                            - [`::absorb_roots_answers_and_challenge`](../../crypto/stark/src/multilinear_block.rs#L5895)
                              - side track: transcript absorb&squeeze:
                                  - ...
                            - [`inproc::bind_workers`] ???
                - [`cluster_levels::prove_leaf_with_artifacts`](../../prover/src/block_whir/cluster/tcp.rs#L2200) 
        - if cluster proving failed:
          - return [`cluster_tcp::prove_reference_for_program`](../../prover/src/lfm/cluster_levels.rs#L2641)
            - ???
        - if cluster proving succeeded but no LeafMap was returned:
          - return [W] [`cluster_tcp::prove_one_range`](../../prover/src/lfm/cluster_levels.rs#L2646)
          - [`levels::prove_block_levels_program`](../../prover/src/lfm/cluster_levels.rs#L2748)
            - ????
      - if the produced proof does not verify:
        - [W] [`cluster_levels::prove_range_compression_reference_unchecked`](../../prover/src/cluster_runner.rs#L545) 
        - [`::prove_reference_for_program`](../../prover/src/lfm/cluster_levels.rs#L2788)
  - BASE PROOF ONLY
    - [W] [`cmd_prove_block_base`](../../bin/cli/src/main.rs#L658)

## Common commitment trace
- [`StackedCommitment::commit_inner`](../../crypto/multilinear/src/stacked_eval.rs#L354)
  - [`whir_chain::commit_stacked`](../../crypto/multilinear/src/stacked_eval.rs#L466)
    - GPU:
      - [`gpu::commit_resident`]
        - (???) GPU commit to data that is already in GPU memory (???)
      - [`gpu::commit_parts`]
        - (???) GPU commit to data that is not in GPU memory yet (???)
      - [`CodewordCommitment::from_device_in`](../../crypto/multilinear/src/whir_chain.rs#L1981)
        - (???) "download" codeword + tree from GPU memory (???)
    - CPU fallback:
      - [`assemble`](../../crypto/multilinear/src/whir_chain.rs#L1992)
        - combines `parts` (?) into a single `MLE`
      - [`lift_coefficient`](../../crypto/multilinear/src/whir_chain.rs#L1992)
        - [`MLE::monomial_coefficients`](../../crypto/multilinear/src/whir.rs#L122)
          - transform MLE from evaluation space to coefficient space using "the Möbius transform" (?)
        - bit-reverse coefficients ordering.
      - [`encode`](../../crypto/multilinear/src/whir_chain.rs#L1992)
        - [`bowers_fft_opt_fused(_parallel)`](../../crypto/multilinear/src/whir.rs#L181)
          - "Optimized Parallel Bowers FFT with 2-layer fusion using LayerTwiddles"
            Seems to refer to this paper by Bowers and Lippert: 
            https://www.researchgate.net/publication/220324582_Improved_Twiddle_Access_for_Fast_Fourier_Transforms
            (which is not annotated...)
        - [`in_place_bit_reverse_permute`](../../crypto/multilinear/src/whir.rs#L186)
          - bit-reverse evaluations ordering.
      - [`CodewordCommitment::from_codeword`](../../crypto/multilinear/src/whir_chain.rs#L1994)
        - GPU: [`gpu::commit_tree_ext3`](../../crypto/multilinear/src/whir_commit.rs#L565)
          - [ASSUMPTION]: this path produces the same output as the below CPU path.
        - CPU: [W] [`::from_codeword_on_host`](../../crypto/multilinear/src/whir_commit.rs#L578)
          - [`::from_codeword_on_host_in`](../../crypto/multilinear/src/whir_commit.rs#L587)
            - see below
      - [`CodewordCommitment::from_codeword_on_host_in`](../../crypto/multilinear/src/whir_chain.rs#L1995)
        - [`hash_leaf`](../../crypto/multilinear/src/whir_commit.rs#L620)
          - chunk codeword into 'blocks' of `2^log_folding` values each, with values spaced `2^(log_domain_size-log_folding)` entries apart
          - hash each block (= leaf)
          - reorder leafs, based on desired `LeafOrder`
        - [`Tree::build_from_hashed_leaves`](../../crypto/multilinear/src/whir_commit.rs#L636)
          - build a merkle tree from hashed leaves
  - [`whir_chain::commit_joint_stacked_for`](../../crypto/multilinear/src/stacked_eval.rs#L478)
    - ...

## Random notes
[`lfm::levels`](../../prover/src/lfm/levels.rs#L1):
- base: the WHIR proof of the guest execution (not itself a level)
- 1: verifies the base proof in-guest
- k+1: "verifies level `k`'s proof in-guest", i.e., recursion.