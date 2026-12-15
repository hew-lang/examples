# Durable job service

Run a sequence of commands, inspect its progress, restart the service and decide
whether interrupted work should run again. Jobs and individual attempts live in
SQLite. Two supervised Hew workers execute commands with structured arguments,
timeouts and an output budget. The lifecycle uses `machines/job_pipeline.hew`.

From the repository root, with the Hew release named in the
[repository README](../../README.md):

```sh
make job-service
./build/apps/job_service/main jobs.db 8080
```

The service binds to `127.0.0.1`. Its arguments are the database path and port;
they default to `jobs.db` and `8080`. Use one service instance per database.
This is a trusted local development tool: a caller can execute programs with
the service account's permissions. It inherits the environment and working
directory. The API has no authentication or remote deployment configuration.

## Recover a lost reply

Choose an `Idempotency-Key` before you submit a job. Run this command twice,
even across a restart, to retrieve the same job ID. On a fresh database the
first ID is 1. Use the returned ID in the inspection commands.

```sh
curl -s http://127.0.0.1:8080/jobs \
  -H 'Content-Type: application/json' \
  -H 'Idempotency-Key: demo-42' \
  -d '{"steps":[{"program":"printf","args":["%s\n","first step"]},{"program":"sleep","args":["10"]}],"timeout_ms":30000,"max_output_bytes":4096}'
curl -s http://127.0.0.1:8080/jobs/1
curl -s http://127.0.0.1:8080/jobs/1/attempts
```

The service commits the key and the job together. Sending the same key and
submission returns the current snapshot with HTTP 202. It never schedules
another attempt. Changing any step, argument or limit under that key returns
409. The comparison uses the decoded submission, so JSON field order and
whitespace can change. Keys are case-sensitive, occupy 1–128 bytes and stay
bound for the lifetime of the database. Without a key, each POST creates a
job. Existing databases retain their jobs without assigning them keys.

## Command limits

Each submission has 1–32 steps. Each step has a program and an array of up to
128 arguments. No shell expands those arguments. `timeout_ms` is a per-step
limit from 1 to 60000; `max_output_bytes` is the capture budget for an attempt,
from 0 to 65536. The budget also bounds retained UTF-8 output after decoding.
The command's standard input is closed. Standard output and
standard error are captured separately by the process helper, then stored
together in that order after each step. Progress is the percentage of steps
completed, so a running command keeps the previous percentage until it exits.

Stop the service with Ctrl-C or SIGTERM, then run the same command with the same
database. Shutdown stops dispatch, cancels active captures and reaps their owned
children. Completed results survive. Unfinished jobs are `Interrupted`, including
queued work recovered at startup. Recovery never launches work automatically.
The attempts endpoint preserves previous results and their attempt numbers.

## Reconcile an interrupted attempt

Read the attempts and check the destination of the command before requesting
another attempt. In the [recovery test](test_service.py), the inventory
command records delivery `delivery-42` and adds seven units in one transaction
in a second database. The service dies before the command acknowledges the
delivery. Its job journal still says `Processing` and recovers to
`Interrupted`, while the inventory already contains the receipt.

The test resubmits the original request with its key to find the job. It can
safely call `/retry` because the command receives the delivery ID as an
argument and returns the existing receipt. The history then shows two
attempts, one interrupted and one done. Stock increased only once. For a
command without such a receipt, check the destination directly and leave the
job interrupted if the result is uncertain.

To retry a job or request cancellation, use its ID.

```sh
curl -s -X POST http://127.0.0.1:8080/jobs/1/retry
curl -s -X POST http://127.0.0.1:8080/jobs/1/cancel
```

Retry accepts `Failed`, `Cancelled` and `Interrupted` jobs and starts again at
the first step. It does not resume from the last percentage. A process may have
performed an external effect before its result was committed; retrying may
repeat that effect. There is no automatic retry or exactly-once promise.

Cancellation of queued work is immediate. For running work it first records a
cancellation request, then the worker cancels its capture, kills and reaps the
owned child, and records `Cancelled`. Poll the job for that terminal result.
Only the direct child is owned; commands must manage any descendants they start.
A forced service kill or power loss cannot run cleanup; inspect any remaining
external processes before retrying. SQLite transactions keep the current job
and attempt status together. They cannot transact with external command effects.

| Request | Result |
| --- | --- |
| `GET /health` | Service readiness |
| `POST /jobs` | Submit JSON or recover a keyed submission, HTTP 202 with job snapshot |
| `GET /jobs/{id}` | Current status, attempt number, progress and result |
| `GET /jobs/{id}/attempts` | All attempts, in order |
| `POST /jobs/{id}/retry` | Explicitly queue another attempt |
| `POST /jobs/{id}/cancel` | Request cancellation |

Invalid submissions return 400, unknown jobs return 404 and invalid lifecycle
operations return 409. A nonzero exit, launch failure, timeout or capture-limit
failure ends the attempt as `Failed`. The HTTP codec bounds request buffering;
the service also caps submissions at 65536 bytes and request handling at five
seconds. Requests are handled one at a time while workers continue independently.

## Run the recovery test

Run the native application checks with Python 3.

```sh
make test-job-service
```

The test uses temporary databases, loopback HTTP and controlled Python
children. It checks key insertion rollback, lost replies, a service kill
after the inventory commit, changed-input refusals and receipt reconciliation.
On Linux it verifies and reaps the exact orphan process. It also checks
ordinary shutdown, cancellation, failures, process limits and an explicit
retry that repeats an unprotected effect.
