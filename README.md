# Hew Examples

Run the weather-station example from this directory:

```sh
hew run getting-started/language-tour.hew
```

It prints `Frost warning at Airport`. Change the Harbour reading from zero to
minus one and run it again to issue a second warning.

## Getting Started

| Example | What to try | Test |
| --- | --- | --- |
| [Weather readings](getting-started/language-tour.hew) | Collect station names with records, vectors and a loop | [Weather reading tests](tests/language_tour_test.hew) |
| [First actor](actors/counter.hew) | Send visits to a counter and read its running total | [Counter tests](tests/counter_test.hew) |
| [Supervised weather station](getting-started/four-pillars.hew) | Decode readings, process a batch concurrently and recover from an alarm failure | [Station tests](tests/four_pillars_test.hew) |

## Actors and Concurrency

| Example | Description | Test |
|---------|-------------|------|
| [counter.hew](actors/counter.hew) | Your first actor: owned state, `let` and `var` fields, one handler at a time | [counter_test](tests/counter_test.hew) |
| [request-response.hew](actors/request-response.hew) | Replies, typed failures (`ActorError<E, Req>`) and concurrent asks | [request_response_test](tests/request_response_test.hew) |
| [pipeline.hew](actors/pipeline.hew) | A chain of actors where replies and failures flow back | [pipeline_test](tests/pipeline_test.hew) |
| [lambda-actors.hew](actors/lambda-actors.hew) | Inline actors written like closures, with inferred private mutable state | — |
| [backpressure.hew](actors/backpressure.hew) | Bounded mailboxes and what happens when they are full | [backpressure_test](tests/backpressure_test.hew) |
| [channels.hew](actors/channels.hew) | A bounded `stream.pipe` between two concurrent tasks | — |
| [chat-room.hew](actors/chat-room.hew) | Broadcasting to actors held in a collection | [chat_room_test](tests/chat_room_test.hew) |
| [presence.hew](actors/presence.hew) | Track who is online by monitoring connection actors | [presence_test](tests/presence_test.hew) |
| [select-race.hew](actors/select-race.hew) | First reply or completion with `select` and `after` deadlines | [select_race_test](tests/select_race_test.hew) |
| [structured-concurrency.hew](actors/structured-concurrency.hew) | `scope`, `fork`, `await` and deadlines | [structured_concurrency_test](tests/structured_concurrency_test.hew) |
| [fan_out_fan_in.hew](actors/fan_out_fan_in.hew) | Scatter work across actors, gather the replies: a MapReduce word count | [fan_out_fan_in_test](tests/fan_out_fan_in_test.hew) |
| [producer_consumer.hew](actors/producer_consumer.hew) | A consumer pulling a `receive gen fn` stream from a producer actor | — |
| [periodic.hew](actors/periodic.hew) | Timer-driven actors with `#[every]` and lifecycle hooks | — |
| [debounce.hew](actors/debounce.hew) | Collapse a burst of events into one, with a cancellable timer | [debounce_test](tests/debounce_test.hew) |
| [refreshing-cache.hew](actors/refreshing-cache.hew) | A cache that renews entries in use before they expire, without keeping the program open | [refreshing_cache_test](tests/refreshing_cache_test.hew) |
| [telemetry.hew](actors/telemetry.hew) | A control loop whose slow uplink drops old samples instead of delaying it | [telemetry_test](tests/telemetry_test.hew) |

## Supervision and Fault Tolerance

| Example | Description | Test |
|---------|-------------|------|
| [supervision-basics.hew](supervision/supervision-basics.hew) | Supervisors, restart strategies and crash hooks | [supervision_basics_test](tests/supervision_basics_test.hew) |
| [nested-supervisors.hew](supervision/nested-supervisors.hew) | A supervision tree and escalation to the parent | — |
| [service-stack.hew](supervision/service-stack.hew) | `rest_for_one`: restart a service and what depends on it | [service_stack_test](tests/service_stack_test.hew) |
| [worker-pool.hew](supervision/worker-pool.hew) | Supervised `children` with one handle per worker | [worker_pool_test](tests/worker_pool_test.hew) |
| [lease.hew](supervision/lease.hew) | `link`: stop an exporter when the actor holding its lock crashes | [lease_test](tests/lease_test.hew) |

## Language Features

| Example | Description | Test |
|---------|-------------|------|
| [control-flow.hew](language/control-flow.hew) | Pattern-driven control flow (`let … else`, `if let`, `while let`) and labelled loops | [control_flow_test](tests/control_flow_test.hew) |
| [enums-and-options.hew](language/enums-and-options.hew) | Enums, pattern matching and `Option<T>` | [enums_and_options_test](tests/enums_and_options_test.hew) |
| [error-handling.hew](language/error-handling.hew) | Failing functions, `?`, `handle` and error types | [error_handling_test](tests/error_handling_test.hew) |
| [collections.hew](language/collections.hew) | `Vec`, `HashMap` and `HashSet` in everyday use | [collections_test](tests/collections_test.hew) |
| [closures.hew](language/closures.hew) | Closures: capture, function values and factories | [closures_test](tests/closures_test.hew) |
| [generators.hew](language/generators.hew) | Lazy sequences with `gen fn`, `yield` and iterator adaptors | [generators_test](tests/generators_test.hew) |
| [generic_nested.hew](language/generic_nested.hew) | Generic types, nested type arguments and trait bounds | [generic_nested_test](tests/generic_nested_test.hew) |
| [dyn_dispatch.hew](language/dyn_dispatch.hew) | Traits, static generics and `dyn Trait` objects | — |
| [type-inference.hew](language/type-inference.hew) | Where Hew infers types, and where you write them | — |
| [resources.hew](language/resources.hew) | Deterministic cleanup with `#[resource]`, `#[linear]` and `defer` | — |
| [macros.hew](language/macros.hew) | Declarative macros: `macro name { (pattern) => ... }` | — |
| [regex.hew](language/regex.hew) | Regular expressions with `std.text.regex` and `re"..."` patterns | — |
| [wire-types.hew](language/wire-types.hew) | `#[wire]` types: stable, versionable data contracts in JSON and CBOR | [wire types tests](tests/wire_types_test.hew) |
| [cli-argparse.hew](language/cli-argparse.hew) | Command-line parsing with `std.cli` and typed errors | [cli_argparse_test](tests/cli_argparse_test.hew) |

[tests/language_test.hew](tests/language_test.hew) also checks core language features on their own, without importing an example.

## State Machines

| Example | Description | Test |
|---------|-------------|------|
| [turnstile.hew](machines/turnstile.hew) | The classic coin-operated turnstile, as a Hew `machine` | [turnstile_test](tests/turnstile_test.hew) |
| [retry_comparison.hew](machines/retry_comparison.hew) | One retry policy written twice: enum and `match`, then `machine` | [retry_comparison_test](tests/retry_comparison_test.hew) |
| [job_pipeline.hew](machines/job_pipeline.hew) | A background job's lifecycle as a machine with a composite state | [job_pipeline_test](tests/job_pipeline_test.hew) |
| [circuit_breaker.hew](machines/circuit_breaker.hew) | A circuit breaker guarding a flaky service | [circuit_breaker_test](tests/circuit_breaker_test.hew) |
| [csv_reader.hew](machines/csv_reader.hew) | A CSV reader driven by a state machine | [csv_reader_test](tests/csv_reader_test.hew) |
| [login_session.hew](machines/login_session.hew) | A login protocol machine with an audit trail that watches it | [login_session_test](tests/login_session_test.hew) |

## Algorithms

| Example | Description | Test |
|---------|-------------|------|
| [binary_search.hew](algorithms/binary_search.hew) | Binary search over any sorted vector | [binary_search_test](tests/binary_search_test.hew) |
| [merge_sort.hew](algorithms/merge_sort.hew) | Stable merge sort, generic over the element type | [merge_sort_test](tests/merge_sort_test.hew) |
| [prime_sieve.hew](algorithms/prime_sieve.hew) | Sieve of Eratosthenes | [prime_sieve_test](tests/prime_sieve_test.hew) |
| [parallel_primes.hew](algorithms/parallel_primes.hew) | Segmented prime sieve, one segment per actor | [parallel_primes_test](tests/parallel_primes_test.hew) |
| [prime_gaps.hew](algorithms/prime_gaps.hew) | Lazy pipelines over an infinite stream of primes | [prime_gaps_test](tests/prime_gaps_test.hew) |
| [graph_search.hew](algorithms/graph_search.hew) | Depth-first, breadth-first and topological order over a dependency graph | [graph_search_test](tests/graph_search_test.hew) |
| [edit_distance.hew](algorithms/edit_distance.hew) | Edit distance, spelling suggestions and a line diff | [edit_distance_test](tests/edit_distance_test.hew) |
| [knapsack.hew](algorithms/knapsack.hew) | Choosing under a limit: 0/1 knapsack and coin change | [knapsack_test](tests/knapsack_test.hew) |
| [huffman.hew](algorithms/huffman.hew) | Huffman coding: build a prefix code, encode, decode back | [huffman_test](tests/huffman_test.hew) |
| [rle.hew](algorithms/rle.hew) | Run-length encoding: `"AAABBBCCDA"` to `"3A3B2C1D1A"` | [rle_test](tests/rle_test.hew) |
| [regex_engine.hew](algorithms/regex_engine.hew) | A regular-expression engine that never backtracks (a Pike VM) | [regex_engine_test](tests/regex_engine_test.hew) |
| [maze.hew](algorithms/maze.hew) | Generate a maze by depth-first backtracking, then solve it | [maze_test](tests/maze_test.hew) |
| [fft.hew](algorithms/fft.hew) | Radix-2 Cooley–Tukey fast Fourier transform | [fft_test](tests/fft_test.hew) |
| [nbody.hew](algorithms/nbody.hew) | N-body gravitational simulation of the inner solar system | [nbody_test](tests/nbody_test.hew) |
| [pi.hew](algorithms/pi.hew) | Two series for pi, and how fast each converges | [pi_test](tests/pi_test.hew) |
| [mandelbrot.hew](algorithms/mandelbrot.hew) | Mandelbrot set rendered as a PPM (P3) image | [mandelbrot_test](tests/mandelbrot_test.hew) |
| [plasma.hew](algorithms/plasma.hew) | The demoscene plasma effect, rendered as a PPM (P3) image | — |
| [game_of_life.hew](algorithms/game_of_life.hew) | Conway's Game of Life on a toroidal grid | [game_of_life_test](tests/game_of_life_test.hew) |
| [sierpinski.hew](algorithms/sierpinski.hew) | Sierpinski triangle from a single bitwise test | — |
| [cellular_automaton.hew](algorithms/cellular_automaton.hew) | Wolfram elementary cellular automaton (Rule 110) | [cellular_automaton_test](tests/cellular_automaton_test.hew) |
| [fizzbuzz_patterns.hew](algorithms/fizzbuzz_patterns.hew) | FizzBuzz, a diamond, and a multiplication table | [fizzbuzz_patterns_test](tests/fizzbuzz_patterns_test.hew) |
| [quine.hew](algorithms/quine.hew) | A program that prints its own source code | — |

## Data Structures

| Example | Description | Test |
|---------|-------------|------|
| [binary_search_tree.hew](data-structures/binary_search_tree.hew) | A persistent, generic binary search tree | [binary_search_tree_test](tests/binary_search_tree_test.hew) |
| [queue_via_stacks.hew](data-structures/queue_via_stacks.hew) | A FIFO queue built from two LIFO stacks | [queue_via_stacks_test](tests/queue_via_stacks_test.hew) |
| [priority_queue.hew](data-structures/priority_queue.hew) | A binary min-heap, then two jobs it was made for | [priority_queue_test](tests/priority_queue_test.hew) |
| [trie.hew](data-structures/trie.hew) | A prefix tree for autocomplete | [trie_test](tests/trie_test.hew) |
| [union_find.hew](data-structures/union_find.hew) | Disjoint sets with path compression, and Kruskal's algorithm | [union_find_test](tests/union_find_test.hew) |
| [lru_cache.hew](data-structures/lru_cache.hew) | A least-recently-used cache, as a generic actor | [lru_cache_test](tests/lru_cache_test.hew) |

## Networking

| Example | Description | Test |
|---------|-------------|------|
| [http-server.hew](networking/http-server.hew) | A small routing HTTP server with `std.net.http` | [http_server_test](tests/http_server_test.hew) |
| [http-client.hew](networking/http-client.hew) | Outbound HTTP requests against the local http-server | — |
| [gateway.hew](networking/gateway.hew) | An HTTP gateway with a 500 ms budget per page: hedged requests and an optional part it can leave out | [gateway_test](tests/gateway_test.hew) |
| [tcp-proxy.hew](networking/tcp-proxy.hew) | A TCP load balancer that skips servers it cannot reach | [tcp_proxy_test](tests/tcp_proxy_test.hew) |

## Applications

Complete programs in [applications/](applications/). See [applications/README.md](applications/README.md) for usage and invocation details.

The [durable job service](apps/job_service/) combines HTTP routes, SQLite,
supervised workers and bounded child processes. Recover a lost reply with an
idempotency key and check an external receipt before retrying interrupted work.
Build it with `make job-service`; run its native checks with `make test-job-service`.

| Example | Description | Test |
|---------|-------------|------|
| [calc_repl.hew](applications/calc_repl.hew) | A calculator REPL with variables and functions | [calc_repl_test](tests/calc_repl_test.hew) |
| [json_parser.hew](applications/json_parser.hew) | A JSON parser and pretty-printer with precise errors | [json_parser_test](tests/json_parser_test.hew) |
| [base64.hew](applications/base64.hew) | Base64 encoding and decoding, bit by bit | [base64_test](tests/base64_test.hew) |
| [lz77.hew](applications/lz77.hew) | LZ77 sliding-window compression | [lz77_test](tests/lz77_test.hew) |
| [ascii_art.hew](applications/ascii_art.hew) | Render a PPM image as ASCII art | [ascii_art_test](tests/ascii_art_test.hew) |
| [grep.hew](applications/grep.hew) | Search files for a fixed string, like `grep -F -n`, with `-i`, `-v` and `-c` | [grep_test](tests/grep_test.hew) |
| [access_log.hew](applications/access_log.hew) | Visits, busiest pages and server errors in a web server's log | [access_log_test](tests/access_log_test.hew) |
| [procfile.hew](applications/procfile.hew) | Run the processes in a Procfile together, as `foreman` does | [procfile_test](tests/procfile_test.hew) |
| [word_freq.hew](applications/word_freq.hew) | The most frequent words in a text | [word_freq_test](tests/word_freq_test.hew) |
| [wordsearch.hew](applications/wordsearch.hew) | A word search puzzle generator | [wordsearch_test](tests/wordsearch_test.hew) |
| [file-io.hew](applications/file-io.hew) | Read a text file and save its summary in a new directory | — |
| [job_runner.hew](applications/job_runner.hew) | Retrying jobs by the kind of failure a worker reports | [job_runner_test](tests/job_runner_test.hew) |
| [sqlite_demo.hew](applications/sqlite_demo.hew) | An in-memory SQLite database behind an actor (ecosystem) | — |
| [blog_cms.hew](applications/blog_cms.hew) | A small blog with an admin panel: SQLite, HTTP and HTML (ecosystem) | — |
| [csv_pg_stats.hew](applications/csv_pg_stats.hew) | Load a CSV file into PostgreSQL and report column statistics (ecosystem) | — |
| [image_batch.hew](applications/image_batch.hew) | Resize a batch of images listed in a CSV file (ecosystem) | — |

## Projects

Larger programs, each in its own directory.

| Example | Description | Test |
|---------|-------------|------|
| [kv-store.hew](kv-store/kv-store.hew) | A TCP key-value store with transactions: an actor per connection and a transaction `machine` | [kv_store_test](tests/kv_store_test.hew) |
| [md-renderer.hew](md-renderer/md-renderer.hew) | Markdown to HTML, driven by a state machine | [md_renderer_test](tests/md_renderer_test.hew) |
| [tracer.hew](ray-tracer/tracer.hew) | A path tracer that renders rows in parallel with a supervised actor pool | [tracer_test](tests/tracer_test.hew) |
| [ray-server.hew](ray-tracer/ray-server.hew) | A TCP render server for the path tracer, backed by the same actor pool | [ray_server_test](tests/ray_server_test.hew) |
| [farm.hew](ray-tracer/farm.hew) | Render the path tracer's image on every machine that joins, even halfway through | — |
| [autograd.hew](microgpt/autograd.hew) | Scalar reverse-mode automatic differentiation on a tape | [microgpt_test](tests/microgpt_test.hew) |
| [microgpt.hew](microgpt/microgpt.hew) | A complete GPT, trained and sampled in pure Hew ([details](microgpt/README.md)) | [microgpt_test](tests/microgpt_test.hew) |
| [shipping.hew](embedding/shipping.hew) | Shipping rules in Hew, called from a [C program](embedding/checkout.c) (`make checkout`) | [shipping_test](tests/shipping_test.hew), `make test-checkout` |
| [rolling_upgrade](apps/rolling_upgrade/) | Replace a running order service with its next version while old clients keep ordering | `make test-rolling-upgrade` |

## Running Examples

```bash
# Install Hew (macOS)
brew tap hew-lang/hew
brew install hew

# Build and run any example
hew build getting-started/language-tour.hew -o tour && ./tour

# Or run directly
hew run actors/counter.hew
```

### Building with make

```bash
make                       # build every runnable example into build/
make actors                # build one category
make build/actors/counter  # build one example
make check                 # compile-check every .hew file
make test                  # run the tests in tests/
make help                  # list all targets and variables
```

`make` uses the `hew` found on your `PATH`; set `HEW_BIN=/path/to/hew` to use
another compiler. Applications marked "ecosystem" depend on the source packages
in the root virtual workspace. `make packages` prepares `.hew/ecosystem` and
runs `hew pkg install --locked` for `applications/` and `apps/job_service/`; no registry publication or
signing key is needed. Building an application or running `make check` prepares
those dependencies automatically.

Set `HEW_ECOSYSTEM_DIR=/path/to/ecosystem` to use your checkout as the source.
Bootstrap copies its working-tree source, including untracked files, into the
workspace without changing your checkout. Unchanged contents are kept in place
so native build caches can be reused. The compiler uses only the workspace's
locked source paths. Without that setting, bootstrap clones the pinned revision
into `.hew/ecosystem-source`. Setup requires git, rsync, a Rust toolchain and
pkg-config; `image_batch` also needs ImageMagick (MagickWand).

CI uses the Hew 0.15.0-rc5 SDK. Bootstrap pins an immutable ecosystem source
commit with the package versions required by the applications, which
`applications/hew.toml` and `apps/job_service/hew.toml` list. Set `HEW_BIN` to
a matching compiler for local checks; `HEW_ECOSYSTEM_DIR` selects a local
ecosystem checkout.

Use `make check CHECK_SOURCES=applications` to check the applications, or leave
`CHECK_SOURCES` empty to check every tracked Hew file.

## Tests

The files in [tests/](tests/) import the examples and call their functions, records and actors directly, so a test exercises the same code the example runs. Two files stand alone: [language_test.hew](tests/language_test.hew) covers core language features and [actors_test.hew](tests/actors_test.hew) a timer behaviour no example asserts. `make test` runs them all with `hew test tests/`. To run one file:

```bash
hew test tests/counter_test.hew
```

Tests run on a deterministic scheduler, so actor examples give the same result on every run. `blog_cms`, `csv_pg_stats` and `image_batch` have shell scripts beside them instead (`applications/test_*.sh`), since they need ecosystem packages and, for some, an external service.

## License

These examples are dual-licensed under [MIT](LICENSE-MIT) and [Apache 2.0](LICENSE-APACHE), at your option, like Hew itself.
