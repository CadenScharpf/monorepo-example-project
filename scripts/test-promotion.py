#!/usr/bin/env python3
"""Exercise the actual reusable workflow shell block against disposable Git refs."""
import os
from pathlib import Path
import subprocess
import tempfile
import textwrap

workflow = Path(__file__).resolve().parents[1] / ".github/workflows/promote-production.yml"
script = textwrap.dedent(workflow.read_text().split("        run: |\n", 1)[1])


def run(args, cwd, env=None, success=True):
    result = subprocess.run(args, cwd=cwd, env=env, text=True, capture_output=True, timeout=30)
    if (result.returncode == 0) != success:
        raise AssertionError(f"{args}: {result.returncode}\n{result.stdout}\n{result.stderr}")
    return result.stdout.strip()


with tempfile.TemporaryDirectory(prefix="promotion-contract-") as folder:
    root = Path(folder)
    remote = root / "origin.git"
    clone = root / "caller"
    run(["git", "init", "--bare", "--initial-branch=main", str(remote)], root)
    run(["git", "clone", str(remote), str(clone)], root)
    run(["git", "config", "user.name", "Fixture"], clone)
    run(["git", "config", "user.email", "fixture@example.invalid"], clone)

    def commit(label):
        (clone / "fixture.txt").write_text(label)
        run(["git", "add", "fixture.txt"], clone)
        run(["git", "commit", "-m", label], clone)
        return run(["git", "rev-parse", "HEAD"], clone)

    def promote(sha, *, event="push", ref="refs/heads/main", tested=None, success=True):
        env = dict(os.environ, GITHUB_EVENT_NAME=event, GITHUB_REF=ref,
                   GITHUB_SHA=sha, TESTED_SHA=tested if tested is not None else sha)
        return run(["bash", "-c", script], clone, env, success=success)

    def production():
        return run(["git", "--git-dir", str(remote), "rev-parse", "refs/heads/production"], root)

    first = commit("first")
    run(["git", "push", "origin", "HEAD:main"], clone)
    # A PR or non-main push cannot create production, even with a valid SHA.
    promote(first, event="pull_request")
    promote(first, ref="refs/heads/feature")
    run(["git", "--git-dir", str(remote), "show-ref", "--verify", "refs/heads/production"], root, success=False)
    promote(first, tested="invalid", success=False)
    promote(first)
    assert production() == first
    promote(first)  # idempotent

    second = commit("second")
    run(["git", "push", "origin", "HEAD:main"], clone)
    run(["git", "checkout", "--detach", first], clone)
    promote(first)  # main moved during tests
    assert production() == first
    promote(second, success=False)  # wrong checkout
    run(["git", "checkout", "--detach", second], clone)
    promote(second)
    assert production() == second

    # A rewritten main that diverges from production may not overwrite it.
    run(["git", "checkout", "--detach", first], clone)
    divergent = commit("divergent")
    run(["git", "push", "--force", "origin", "HEAD:main"], clone)
    promote(divergent, success=False)
    assert production() == second

print("Promotion contract passed: main, PR, SHA mismatch, stale main, no-op, non-fast-forward")
