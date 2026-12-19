"""Run one generator or check as a subprocess and record it."""
import os
import subprocess

from . import paths


def capture(argv, env=None, timeout=None):
    """(exit code, output); the code is None when the process could not finish."""
    full = dict(os.environ, **env) if env else None
    try:
        proc = subprocess.run(argv, cwd=paths.REPO, env=full, text=True, timeout=timeout,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except OSError as e:
        return None, str(e)
    except subprocess.TimeoutExpired as e:
        out = e.output or ""
        if isinstance(out, bytes):
            out = out.decode(errors="replace")
        tail = "\n".join(out.splitlines()[-40:])
        return None, "timed out after %s s" % timeout + ("\n" + tail if tail else "")
    return proc.returncode, proc.stdout


def step(group, name, argv, env=None, timeout=None, save=None):
    code, out = capture(argv, env, timeout)
    tail = out if code is None else "\n".join(out.splitlines()[-40:])
    if save is not None:
        save.parent.mkdir(parents=True, exist_ok=True)
        save.write_text(out, encoding="utf-8")
        tail = "full output: %s\n%s" % (save, tail)
    group.check(name, code == 0, tail)
    return code == 0
