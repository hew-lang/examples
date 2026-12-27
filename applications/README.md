# Hew Applications

Complete programs that use Hew for real work: parsers, codecs, interpreters,
command-line tools, and services built on actors. Each one compiles to a
native binary, and each file opens with a comment that explains what it
shows and how to run it.

Programs marked **\[ecosystem\]** use official `hew.*` packages pinned in
`hew.lock`, and some need an external service.

```bash
# Self-contained programs
hew run applications/<name>.hew
hew run applications/<name>.hew -- <args>

# Ecosystem programs, built against an ecosystem checkout
HEW_ECOSYSTEM_DIR=../ecosystem make build/applications/<name>
./build/applications/<name>
```

| Program | What it does | Hew features on show |
|---|---|---|
| [calc_repl](#calc_replhew) | Calculator with variables and functions | `gen fn` lexer, `indirect enum` syntax tree, one error enum per stage |
| [json_parser](#json_parserhew) | JSON parser and pretty-printer | recursive enum, `Option` cursor, positioned errors |
| [base64](#base64hew) | Base64 encoder and decoder | `bytes`, shifts and masks, `step_by`, `DecodeError` enum |
| [lz77](#lz77hew) | LZ77 compression | token enum, overlapping copies, a decoder that fails on corrupt input |
| [ascii_art](#ascii_arthew) | PPM image to ASCII art | `gen fn` tokenizer, `PpmError`, block averaging |
| [grep](#grephew) | Fixed-string file search with `-i`, `-v` and `-c` | `std.cli` flags, per-file `handle` on `fs.IoError`, grep exit codes |
| [access_log](#access_loghew) | Web server access log reports | `re"..." as m`, an `Iterator` of its own, `std.time.datetime`, `std.fmt` |
| [procfile](#procfilehew) | Process runner for a Procfile | `process.start`, `select`, `scope within`, SIGTERM then SIGKILL |
| [word_freq](#word_freqhew) | Most frequent words in a text | `HashMap`, `HashSet`, `sort.sort_by` |
| [wordsearch](#wordsearchhew) | Word search puzzle generator | `Option` grid lookups, direction table, seeded randomness |
| [file-io](#file-iohew) | Count lines and save a report | UTF-8 input, atomic writes and a new output directory |
| [job_runner](#job_runnerhew) | Job runner that retries by failure kind | `fails` handlers, `ActorError.Failed` versus a crash, `fork` and `await` |
| [sqlite_demo](#sqlite_demohew--ecosystem) | In-memory SQLite queries | database actor, `From<ActorError<sqlite.SqliteError, Req>>`, bound parameters |
| [blog_cms](#blog_cmshew--ecosystem) | Blog with an admin panel | HTTP and SQLite actors, routing enum, HTML escaping |
| [csv_pg_stats](#csv_pg_statshew--ecosystem) | CSV to PostgreSQL to HTML report | PostgreSQL actor, `hew.math.stats`, `Option<Summary>` |
| [image_batch](#image_batchhew--ecosystem) | Batch image resizing | one ImageMagick actor per image, `try_to_i32` |

---

## calc_repl.hew

A calculator with operator precedence, `^` and `%`, variables
(`r = 1.5`, then `pi * r ^ 2`) and the functions `sqrt`, `abs`, `floor`,
`min` and `max`. The lexer is a failing generator, the parser builds an
`indirect enum Expr` by recursive descent, and evaluation is a `match` over
the tree. Lexer, parser and evaluator each have their own error enum, which
`CalcError` wraps so `?` converts them; lexer and parser errors point at the
offending column.

```bash
hew run applications/calc_repl.hew          # a scripted session that ends with errors from each stage
hew run applications/calc_repl.hew -- -i    # interactive; Ctrl-D quits
```

---

## json_parser.hew

A complete RFC 8259 JSON parser: objects, arrays, numbers validated against
the JSON grammar, and strings with every escape, including `\uXXXX`
surrogate pairs. Malformed input fails with a `JsonError` that says what was
expected and where. The program prints a sample document as indented JSON
and shows the error for a dozen malformed inputs; the tests check that
printing and re-parsing is stable.

```bash
hew run applications/json_parser.hew
```

---

## base64.hew

Base64 encoding and decoding on `bytes`, so UTF-8 text and arbitrary binary
data round-trip. Three bytes become four 6-bit characters through shifts and
masks; decoding fails with a `DecodeError` on a bad length, character or
padding. The tests check this codec against the RFC 4648 test vectors and
against `std.encoding.base64`.

```bash
hew run applications/base64.hew
```

---

## lz77.hew

LZ77 compression in the LZSS style DEFLATE uses: the token stream is an enum
of `Literal(char)` and `Copy { offset, length }`, with a 4096-character
window. The output shows each input's tokens (copies as `<offset,length>`),
an estimated compressed size, an overlapping copy that turns one `a` into a
run, and a corrupt stream that the decoder rejects.

```bash
hew run applications/lz77.hew
```

---

## ascii_art.hew

Renders a plain-text PPM (`P3`) image as ASCII art scaled to 80 columns,
averaging each block of pixels. A failing generator yields the numbers in the
file and skips `#` comments; truncated or malformed files fail with a
`PpmError`. With no argument it renders a built-in shaded sphere.

```bash
hew run applications/ascii_art.hew
hew run applications/ascii_art.hew -- image.ppm
hew run algorithms/plasma.hew > plasma.ppm && hew run applications/ascii_art.hew -- plasma.ppm
```

---

## grep.hew

Searches files for a fixed string and prints matching lines with their line
numbers, like `grep -F -n`. `-i` ignores case, `-v` selects the lines that do
not match and `-c` prints counts only; `std.cli` parses the flags and writes
the `--help` text. A file that cannot be read is reported on stderr and
skipped. The exit status follows grep: 0 when a line was selected, 1 when
none was, 2 on an error.

```bash
hew run applications/grep.hew -- [-i] [-v] [-c] <pattern> <file>...
hew run applications/grep.hew -- -i import applications/grep.hew
```

---

## access_log.hew

Reads an access log in the Common Log Format and prints one of three reports:
visits (requests from one address with no gap over 30 minutes), the busiest
pages, or the hours with server errors. Named groups in one `re"..."` pattern
become the fields of a request. The log is read a line at a time and `Visits`
is an iterator, so the file can be larger than memory.

```bash
hew run applications/access_log.hew                      # visits in a built-in sample
hew run applications/access_log.hew -- pages access.log
hew run applications/access_log.hew -- errors access.log
```

---

## procfile.hew

Starts every command in a Procfile and prints their output with each process's
name in front. When one ends, or on Ctrl-C, the others get SIGTERM and five
seconds to finish before they are killed. The exit status is that of the first
process to end.

```bash
printf 'tick: while sleep 1; do echo tick; done\njob: sleep 3; echo done\n' > Procfile
hew run applications/procfile.hew
```

A process that a command leaves running in the background is not stopped. Start
the program itself, with `exec` if the command needs a shell first.

---

## word_freq.hew

Counts the words in a text and prints the most frequent ones with a bar
chart, skipping common words such as "the" and "and". Counting uses a
`HashMap`, the stop words are a `HashSet`, and `sort.sort_by` ranks the
results so the output does not depend on map order. Reads a file when given
one, or a built-in sample.

```bash
hew run applications/word_freq.hew
hew run applications/word_freq.hew -- notes.txt
```

---

## wordsearch.hew

Places ten words in a 15x15 grid in any of eight directions, fills the rest
with random letters, and prints the puzzle, an answer key and the solution.
The grid's `at(row, col)` returns `None` off the edge, so checking whether a
word fits needs no separate bounds arithmetic. The generator is seeded, so
every run prints the same puzzle.

```bash
hew run applications/wordsearch.hew
```

---

## file-io.hew

Count the lines in a UTF-8 file and print its longest line. To keep the
summary, supply the name of a new directory as a second argument.

```sh
hew run applications/file-io.hew -- applications/README.md
hew run applications/file-io.hew -- applications/README.md report
```

The second command writes `report/summary.txt` and leaves an existing
`report` directory untouched.

## job_runner.hew

Runs a batch of jobs in rounds on a pool of three worker actors and decides
each job's fate by how its attempt ended. The worker's handler is declared
`fails WorkError`, so the caller can tell a transient error (retry), a
permanent one (give up at once) and a worker crash (retry on the replacement)
apart in one `match` over `ActorError<WorkError, Req>`. Each round starts its calls
with `fork` and collects the replies in order with `await`, so the work runs
concurrently and the output is still deterministic.

```bash
hew run applications/job_runner.hew
```

---

## sqlite_demo.hew — \[ecosystem\]

Creates an in-memory SQLite database with `spawn sqlite.Db { path: ":memory:" }`,
inserts three rows with bound text, integer and NULL parameters, queries them
back with a bound filter, and shows a rejected statement handled as an error.
An actor call fails with an `ActorError`; one `From` impl folds it into the
program's `DbError`, so every statement is a single `?`.

```bash
HEW_ECOSYSTEM_DIR=../ecosystem make build/applications/sqlite_demo
./build/applications/sqlite_demo
```

---

## blog_cms.hew — \[ecosystem\]

A blog with an admin panel on port 9832, backed by SQLite and served by the
`hew.net.http` server actor. Each request maps to a `Route` (a `match` on the
method and path segments, with post ids parsed as integers), each route runs
its query, and the reply is an HTML page escaped with `template.escape` or a
redirect. A missing form field is a 400 page and a database failure a 500
page; the server keeps running. `test_blog_cms.sh` exercises every route.

| Route | Action |
|---|---|
| `GET /` | list posts |
| `GET /posts/{id}` | view a post |
| `GET /admin` | admin panel |
| `POST /admin/new` | create a post (form fields `title`, `body`, `author`) |
| `POST /admin/{id}/delete` | delete a post |

```bash
HEW_ECOSYSTEM_DIR=../ecosystem make build/applications/blog_cms
cd applications && ../build/applications/blog_cms    # creates blog.db here
curl http://localhost:9832/
```

---

## csv_pg_stats.hew — \[ecosystem\]

Loads a CSV file into a temporary PostgreSQL table, reads each column back,
and writes an HTML report to stdout with the count, minimum, maximum, mean
and standard deviation of every numeric column (from `hew.math.stats`).
Headers are quoted as SQL identifiers and values are bound as parameters.
Requires a PostgreSQL server; `test_csv_pg_stats.sh` skips when `$PGURL` is
not set.

```bash
HEW_ECOSYSTEM_DIR=../ecosystem make build/applications/csv_pg_stats
./build/applications/csv_pg_stats applications/sample_data.csv \
    "host=localhost dbname=mydb" > report.html
```

---

## image_batch.hew — \[ecosystem\]

Reads a jobs file and resizes each image with its own `hew.image.magick`
actor. A row with a missing column or a bad size, or an image that fails to
load or write, is reported and skipped; the exit status is 1 if anything was
skipped. The package finds ImageMagick 7 through `pkg-config`.
`test_image_batch.sh` skips when the ImageMagick tools are missing.

```bash
HEW_ECOSYSTEM_DIR=../ecosystem make build/applications/image_batch
./build/applications/image_batch applications/jobs.csv
```

Jobs file format (`jobs.csv`):

```
input,output,width,height
photo.jpg,thumb.png,100,100
photo.jpg,small.png,32,32
```
