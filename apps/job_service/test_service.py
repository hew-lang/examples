#!/usr/bin/env python3
"""Exercise the compiled service through HTTP, SQLite and real owned children."""

import http.client
import json
import os
from pathlib import Path
import signal
import socket
import sqlite3
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request


def receive_stock(ledger, delivery, units):
    """An independent command can commit a receipt together with its effect."""
    with sqlite3.connect(ledger) as db:
        db.execute("BEGIN IMMEDIATE")
        db.execute("CREATE TABLE IF NOT EXISTS stock (count INTEGER NOT NULL)")
        db.execute("CREATE TABLE IF NOT EXISTS receipts (delivery TEXT PRIMARY KEY, units INTEGER NOT NULL)")
        receipt = db.execute("SELECT units FROM receipts WHERE delivery=?", [delivery]).fetchone()
        if receipt is None:
            db.execute("INSERT INTO stock SELECT 0 WHERE NOT EXISTS (SELECT 1 FROM stock)")
            db.execute("UPDATE stock SET count=count+?", [units])
            db.execute("INSERT INTO receipts VALUES (?,?)", [delivery, units])
        elif receipt != (units,):
            raise ValueError("delivery already has a different quantity")
    return f"received {units} for {delivery}"


def hold_result(marker, release):
    pending = marker.with_suffix(".pending")
    pending.write_text(str(os.getpid()))
    pending.replace(marker)
    eventually("release command output", release.exists, seconds=90)


def child(mode, *arguments):
    if mode == "emit":
        print(arguments[0], flush=True)
    elif mode == "fail":
        print("deliberate failure", flush=True)
        sys.exit(7)
    elif mode == "large":
        print("x" * 65536, flush=True)
    elif mode == "receive":
        ledger, delivery, units, marker, release = arguments
        receipt = receive_stock(ledger, delivery, int(units))
        # The external commit is visible, but the worker has no acknowledgement.
        hold_result(Path(marker), Path(release))
        print(receipt, flush=True)
    elif mode == "gate":
        marker, release, effects = map(Path, arguments)
        with effects.open("a") as stream:
            stream.write("external effect\n")
        hold_result(marker, release)
        print("released", flush=True)
    else:
        raise AssertionError(mode)


def eventually(description, predicate, seconds=15):
    deadline = time.monotonic() + seconds
    last = None
    while time.monotonic() < deadline:
        last = predicate()
        if last:
            return last
        time.sleep(0.02)
    raise AssertionError(f"timed out: {description}; last={last!r}")


def alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


def linux_identity(pid):
    """Capture process birth and command identity before the service dies."""
    directory = Path("/proc") / str(pid)
    fields = (directory / "stat").read_text().rsplit(") ", 1)[1].split()
    return fields[19], (directory / "cmdline").read_bytes()


def reap_owned_orphan(pid, identity):
    # Linux reparents children to this test's subreaper after the service dies.
    # Recheck birth/command identity before signalling an orphan's exact PID.
    if linux_identity(pid) != identity:
        raise AssertionError(f"owned child identity changed: {pid}")
    os.kill(pid, signal.SIGKILL)
    eventually("owned orphan reaped", lambda: os.waitpid(pid, os.WNOHANG)[0] == pid)


def verify(binary):
    binary = str(Path(binary).resolve())
    fixture = str(Path(__file__).resolve())
    if sys.platform == "linux":
        # Keep abrupt-death cleanup under this harness rather than relying on
        # the host's PID 1 to reap the deliberately orphaned test child.
        import ctypes
        if ctypes.CDLL(None, use_errno=True).prctl(36, 1, 0, 0, 0) != 0:
            raise OSError(ctypes.get_errno(), "cannot adopt owned orphan children")
    with tempfile.TemporaryDirectory(prefix="job-service-") as temporary:
        root = Path(temporary)
        database = root / "jobs.db"
        with socket.socket() as reservation:
            reservation.bind(("127.0.0.1", 0))
            port = reservation.getsockname()[1]
        base = f"http://127.0.0.1:{port}"
        service = None
        owned_orphans = {}
        log = (root / "service.log").open("w+")

        def request(path, body=None, expected=200, key=None):
            data = None if body is None else json.dumps(body).encode()
            query = urllib.request.Request(base + path, data=data, headers={"Content-Type": "application/json"})
            if key is not None:
                query.add_header("Idempotency-Key", key)
            try:
                response = urllib.request.urlopen(query, timeout=5)
            except urllib.error.HTTPError as error:
                response = error
            with response:
                value = json.load(response)
                assert response.status == expected, (path, response.status, expected, value)
                return value

        def ready():
            assert service.poll() is None, f"service exited with {service.returncode}"
            try:
                return request("/health") == {"status": "ok"}
            except (ConnectionError, urllib.error.URLError):
                return False

        def start():
            nonlocal service
            service = subprocess.Popen([binary, str(database), str(port)], stdout=log, stderr=log)
            eventually("service ready", ready)

        def stop():
            service.send_signal(signal.SIGTERM)
            assert service.wait(timeout=15) == 0, "graceful service shutdown failed"

        def step(mode, *arguments):
            return {"program": sys.executable, "args": [fixture, "--child", mode, *map(str, arguments)]}

        def submit(steps, timeout=30000, budget=65536):
            return request("/jobs", {"steps": steps, "timeout_ms": timeout, "max_output_bytes": budget}, 202)["id"]

        def status(job):
            return request(f"/jobs/{job}")

        def terminal(job, state):
            return eventually(f"job {job} reaches {state}", lambda: (snapshot if (snapshot := status(job))["status"] == state else None))

        def recover_delivery():
            # Lose the POST response. The client knows its key but no job ID.
            key = "delivery-42"
            ledger = root / "inventory.db"
            marker, release = root / "receipt.pid", root / "acknowledge"
            order = {
                "steps": [step("receive", ledger, key, 7, marker, release)],
                "timeout_ms": 30000,
                "max_output_bytes": 4096,
            }

            def check_inventory():
                with sqlite3.connect(ledger) as db:
                    assert db.execute("SELECT * FROM receipts").fetchall() == [(key, 7)]
                    assert db.execute("SELECT count FROM stock").fetchall() == [(7,)]

            # Reject invalid identities. A failed key insert must also roll back
            # the job insert in the same transaction, leaving nothing to run.
            with sqlite3.connect(database) as db:
                before = db.execute("SELECT COUNT(*) FROM jobs").fetchone()
                db.execute(
                    "CREATE TRIGGER reject_key BEFORE INSERT ON submissions "
                    "WHEN NEW.request_key='blocked' BEGIN SELECT RAISE(ABORT,'blocked'); END"
                )
            request("/jobs", order, 400, "")
            request("/jobs", order, 400, "x" * 129)
            request("/jobs", order, 500, "blocked")
            with sqlite3.connect(database) as db:
                assert db.execute("SELECT COUNT(*) FROM jobs").fetchone() == before
                db.execute("DROP TRIGGER reject_key")
            assert not ledger.exists()

            connection = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
            try:
                connection.request(
                    "POST",
                    "/jobs",
                    json.dumps(order),
                    {"Content-Type": "application/json", "Idempotency-Key": key},
                )
                eventually("inventory committed before acknowledgement", marker.exists)
                if sys.platform == "linux":
                    orphan = int(marker.read_text())
                    identity = linux_identity(orphan)
                    assert fixture.encode() in identity[1] and str(marker).encode() in identity[1]
                    owned_orphans[orphan] = identity
                check_inventory()
                service.kill()
                exit_code = service.wait(timeout=5)
                if os.name == "posix":
                    assert exit_code == -signal.SIGKILL
            finally:
                connection.close()  # Never read the submission response.
                if sys.platform != "linux":
                    release.touch()  # Let the orphan exit without signalling an unverified PID.
            if sys.platform == "linux":
                reap_owned_orphan(orphan, owned_orphans[orphan])
                del owned_orphans[orphan]
            with sqlite3.connect(database) as db:
                pending = db.execute(
                    "SELECT jobs.id,jobs.status,attempts.status FROM submissions "
                    "JOIN jobs ON jobs.id=submissions.job_id JOIN attempts ON attempts.job_id=jobs.id "
                    "WHERE request_key=?",
                    [key],
                ).fetchall()
                assert len(pending) == 1 and pending[0][1:] == ("Processing", "Processing"), pending
                print(f"OBSERVED: {key}, service killed, job and attempt still Processing, 7 units committed")
            start()
            # A different JSON field order describes the same checked command.
            recovered = request("/jobs", dict(reversed(list(order.items()))), 202, key)
            job = recovered["id"]
            assert (
                job == pending[0][0] and recovered["status"] == "Interrupted" and recovered["attempts"] == 1
            )
            (attempt,) = request(f"/jobs/{job}/attempts")
            assert attempt["status"] == "Interrupted" and "external effects" in attempt["result"]
            changed = dict(order, steps=[step("receive", ledger, key, 8, marker, release)])
            request("/jobs", changed, 409, key)
            request("/jobs", dict(order, timeout_ms=1000), 409, key)
            assert status(job) == recovered
            try:
                receive_stock(ledger, key, 8)
            except ValueError as conflict:
                assert "different quantity" in str(conflict)
            else:
                raise AssertionError("inventory accepted different units for the same delivery")
            check_inventory()
            # Retry only because this command can return its original receipt.
            release.touch()
            request(f"/jobs/{job}/retry", {})
            settled = terminal(job, "Done")
            assert settled["result"] == f"received 7 for {key}\n" and settled["attempts"] == 2
            assert request("/jobs", order, 202, key) == settled
            journal = request(f"/jobs/{job}/attempts")
            assert [(a["number"], a["status"]) for a in journal] == [(1, "Interrupted"), (2, "Done")]
            check_inventory()
            with sqlite3.connect(database) as db:
                assert db.execute("SELECT COUNT(*) FROM jobs").fetchone() == (before[0] + 1,)
                assert db.execute("SELECT * FROM submissions").fetchall() == [(key, job)]
            print(f"PASS: {key}, job {job}, attempts Interrupted -> Done, one receipt, 7 units, changed input refused")

        try:
            start()
            request("/jobs/999999", expected=404)
            request("/jobs", {"steps": [], "timeout_ms": 1, "max_output_bytes": 0}, 400)
            job = submit([step("emit", "spaces ; $(are) ordinary arguments"), step("emit", "second")])
            done = terminal(job, "Done")
            assert done["attempts"] == 1 and done["progress"] == 100
            assert done["result"] == "spaces ; $(are) ordinary arguments\nsecond\n", done
            request(f"/jobs/{job}/retry", {}, 409)

            marker, release, effects = (root / name for name in ("running.pid", "release", "effects"))
            interrupted = submit([step("emit", "first step"), step("gate", marker, release, effects)])
            eventually("second step process starts", marker.exists)
            progressing = status(interrupted)
            assert progressing["status"] == "Processing" and progressing["progress"] == 50, progressing
            first_pid = int(marker.read_text())
            stop()
            assert not alive(first_pid), "shutdown must reap its owned child"
            with sqlite3.connect(database) as db:
                assert db.execute("SELECT status,attempts FROM jobs WHERE id=?", [interrupted]).fetchone() == ("Interrupted", 1)
            start()
            retained = status(interrupted)
            assert retained["status"] == "Interrupted" and retained["attempts"] == 1
            assert effects.read_text().splitlines() == ["external effect"], "startup must not replay an external effect"
            assert status(job) == done, "completed status must survive restart"
            release.write_text("continue")
            request(f"/jobs/{interrupted}/retry", {})
            retried = terminal(interrupted, "Done")
            assert retried["attempts"] == 2
            assert effects.read_text().splitlines() == ["external effect", "external effect"]
            attempts = request(f"/jobs/{interrupted}/attempts")
            assert [attempt["status"] for attempt in attempts] == ["Interrupted", "Done"], attempts

            cancel_marker, cancel_release, cancel_effects = (root / name for name in ("cancel.pid", "never-release", "cancel-effects"))
            cancelled = submit([step("gate", cancel_marker, cancel_release, cancel_effects)])
            eventually("cancellable child starts", cancel_marker.exists)
            cancelled_pid = int(cancel_marker.read_text())
            parallel_marker, parallel_release, parallel_effects = (root / name for name in ("parallel.pid", "parallel-release", "parallel-effects"))
            parallel = submit([step("gate", parallel_marker, parallel_release, parallel_effects)])
            eventually("second worker progresses independently", parallel_marker.exists)
            queued = submit([step("emit", "must never run")])
            assert request(f"/jobs/{queued}/cancel", {})["status"] == "Cancelled"
            assert request(f"/jobs/{queued}/attempts") == []
            request(f"/jobs/{cancelled}/cancel", {})
            stopped = terminal(cancelled, "Cancelled")
            assert "reaped" in stopped["result"] and not alive(cancelled_pid), stopped
            assert request(f"/jobs/{cancelled}/attempts")[0]["status"] == "Cancelled"
            assert alive(int(parallel_marker.read_text())), "cancellation must preserve the other worker's child"
            parallel_release.write_text("continue")
            terminal(parallel, "Done")

            failed = submit([step("fail")])
            assert "Exited(7)" in terminal(failed, "Failed")["result"]
            limited = submit([step("large")], budget=8)
            assert "OutputLimitExceeded" in terminal(limited, "Failed")["result"]
            timeout_marker, timeout_release, timeout_effects = (root / name for name in ("timeout.pid", "timeout-release", "timeout-effects"))
            timed = submit([step("gate", timeout_marker, timeout_release, timeout_effects)], timeout=500)
            eventually("timeout child starts", timeout_marker.exists)
            assert "TimedOut" in terminal(timed, "Failed")["result"]
            assert not alive(int(timeout_marker.read_text())), "timeout must reap its child"

            recover_delivery()
            stop()
            print("PASS: HTTP submission/progress, durable attempts/restart, explicit retry, cancellation/reaping, failure and process limits")
            if sys.platform == "linux":
                print("PASS: abrupt service death reconciles persisted work without replay; exact owned orphan reaped")
        except BaseException:
            log.flush()
            log.seek(0)
            print(log.read(), file=sys.stderr)
            raise
        finally:
            if service and service.poll() is None:
                service.terminate()
                try:
                    service.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    service.kill()
                    service.wait()
            for pid, identity in owned_orphans.items():
                reap_owned_orphan(pid, identity)
            log.close()


if __name__ == "__main__":
    if sys.argv[1] == "--child":
        child(*sys.argv[2:])
    else:
        verify(sys.argv[1])
