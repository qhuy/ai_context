#!/usr/bin/env python3
"""Supervise the benchmark's agent, preparation and grading processes (POSIX)."""
import argparse
import contextlib
import os
import signal
import subprocess
import sys
import tempfile
import time

TERMINATION_GRACE_SECONDS = 0.2


def _group_exists(pgid):
    try:
        os.killpg(pgid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        # macOS refuses to signal a group whose members are all unreaped
        # zombies: the group still exists until our wait() reaps the leader.
        return True


def _signal_group(pgid, signum):
    try:
        os.killpg(pgid, signum)
    except (ProcessLookupError, PermissionError):
        # Gone, or (macOS EPERM) only zombies left or a member we may not
        # signal: retrying would fail the same way, wait() still reaps ours.
        pass


def _stop_group(proc, grace):
    """Stop descendants even when the leader already exited; reap our child."""
    _signal_group(proc.pid, signal.SIGTERM)
    deadline = time.monotonic() + grace
    while _group_exists(proc.pid) and time.monotonic() < deadline:
        try:
            proc.wait(timeout=0.02)
        except subprocess.TimeoutExpired:
            pass
        time.sleep(0.01)
    if _group_exists(proc.pid):
        _signal_group(proc.pid, signal.SIGKILL)
    proc.wait()


def run_process(command, *, cwd=None, env=None, stdin=None, stdout=None, stderr=None,
                timeout, capture_output=False, termination_grace=None):
    """Run one benchmark phase and stop its process group before returning.

    Capture uses temporary files so a descendant keeping a pipe open cannot
    deadlock collection. This is lifecycle supervision, not an OS sandbox.
    """
    if not hasattr(os, "killpg"):
        raise OSError("benchmark process supervision requires POSIX process groups")
    if capture_output and (stdout is not None or stderr is not None):
        raise ValueError("capture_output cannot be combined with stdout/stderr")
    if timeout <= 0:
        raise subprocess.TimeoutExpired(command, timeout)
    grace = TERMINATION_GRACE_SECONDS if termination_grace is None else termination_grace
    proc = None
    previous = {}

    def interrupted(signum, _frame):
        signal.signal(signal.SIGINT, signal.SIG_IGN)
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        raise SystemExit(128 + signum)

    with contextlib.ExitStack() as stack:
        if capture_output:
            stdout = stack.enter_context(tempfile.TemporaryFile())
            stderr = stack.enter_context(tempfile.TemporaryFile())
        try:
            for signum in (signal.SIGINT, signal.SIGTERM):
                previous[signum] = signal.signal(signum, interrupted)
            proc = subprocess.Popen(command, shell=isinstance(command, str),
                                    executable="/bin/bash" if isinstance(command, str) else None,
                                    cwd=cwd, env=env, stdin=stdin, stdout=stdout, stderr=stderr,
                                    start_new_session=True)
            proc.wait(timeout=timeout)
        finally:
            # Keep interruption from cutting cleanup short, including a second
            # signal while a nested grader is stopping its own probe group.
            for signum in previous:
                signal.signal(signum, signal.SIG_IGN)
            try:
                if proc is not None:
                    _stop_group(proc, grace)
            finally:
                for signum, handler in previous.items():
                    signal.signal(signum, handler)
        captured = []
        if capture_output:
            for stream in (stdout, stderr):
                stream.seek(0)
                captured.append(stream.read().decode("utf-8", errors="replace"))
        return subprocess.CompletedProcess(command, proc.returncode, *(captured or (None, None)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="mode", required=True)
    deadline = sub.add_parser("deadline")
    deadline.add_argument("seconds", type=float)
    for mode in ("agent", "task"):
        command = sub.add_parser(mode)
        command.add_argument("--deadline", required=True, type=float)
        command.add_argument("--workdir", required=True)
        command.add_argument("--stdout", required=True)
        command.add_argument("--stderr", required=True)
        if mode == "agent":
            command.add_argument("--prompt", required=True)
            command.add_argument("--task-id", required=True)
        command.add_argument("command")
    args = parser.parse_args()
    if args.mode == "deadline":
        print(time.monotonic() + args.seconds)
        return 0
    env = dict(os.environ)
    if args.mode == "agent":
        for key in list(env):
            if key.startswith("BENCH_") or key == "AGENT_CMD":
                env.pop(key)
        env.update(BENCH_TASK_ID=args.task_id, BENCH_WORKDIR=args.workdir)
    with contextlib.ExitStack() as stack:
        stdin = stack.enter_context(open(args.prompt, "rb")) if args.mode == "agent" else subprocess.DEVNULL
        stdout = stack.enter_context(open(args.stdout, "ab"))
        stderr = stdout if args.stderr == args.stdout else stack.enter_context(open(args.stderr, "ab"))
        try:
            result = run_process(args.command if args.mode == "agent" else [args.command],
                                 cwd=args.workdir, env=env, stdin=stdin, stdout=stdout, stderr=stderr,
                                 timeout=args.deadline - time.monotonic(), termination_grace=1.0)
            return result.returncode if result.returncode >= 0 else 128 - result.returncode
        except subprocess.TimeoutExpired:
            stderr.write(b"\nBENCH_TIMEOUT: shared cell deadline exceeded\n")
            stderr.flush()
            return 124


if __name__ == "__main__":
    raise SystemExit(main())
