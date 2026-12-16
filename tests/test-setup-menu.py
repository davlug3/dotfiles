#!/usr/bin/env python3
"""Exercise the actual Unix terminal menu with a PTY and mock saved settings."""
import fcntl
import os
import pathlib
import pty
import select
import struct
import subprocess
import tempfile
import termios
import time

REPO = pathlib.Path(__file__).resolve().parents[1]

def run(keys, saved, expected, returncode=0, entry="setup-ui/menu.sh"):
    with tempfile.TemporaryDirectory() as tmp:
        fake = pathlib.Path(tmp, "chezmoi")
        fake.write_text('#!/bin/sh\n[ "$1" = execute-template ] || exit 99\nprintf "%s" "$TEST_SELECTION"\n')
        fake.chmod(0o755)
        env = dict(os.environ, PATH=tmp + os.pathsep + os.environ["PATH"], TERM="xterm", TEST_SELECTION=saved)
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))
        proc = subprocess.Popen(["bash", str(REPO / entry)], stdin=slave, stdout=subprocess.PIPE, stderr=slave, env=env)
        os.close(slave)
        output = b""
        def wait_render():
            nonlocal output
            deadline = time.monotonic() + 6
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.2)[0]:
                    output += os.read(master, 8192)
                    if b"Enter: apply" in output:
                        output = b""
                        return
            raise AssertionError("menu did not render")
        try:
            wait_render()
            for index, key in enumerate(keys):
                os.write(master, key)
                if index < len(keys) - 1:
                    wait_render()
            result, _ = proc.communicate(timeout=6)
            assert proc.returncode == returncode, proc.returncode
            assert result.decode().strip() == expected, result
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
            os.close(master)

run([b"\x1b[B", b"\x1b[B", b" ", b"\r"], "install_nvim,", "install_nvim,ide_flutter")
run([b"\r"], "install_nvim,ide_python,", "install_nvim,ide_python")
run([b" ", b"j", b"j", b" ", b"\r"], "install_nvim,ide_python,", "ide_python")
run([b" ", b"\r"], "install_nvim,", "")
run([b"q"], "install_nvim,", "", 130, entry="setup")
run([b"\x1b"], "install_nvim,", "", 130)
print("PASS: TUI arrow navigation, saved selections, parent gating, empty choice and cancellation")
