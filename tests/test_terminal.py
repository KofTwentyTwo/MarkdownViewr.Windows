################################################
# Copyright (c) 2026 James Maes (KofTwentyTwo) #
# SPDX-License-Identifier: MIT                 #
################################################

import os
import select
import signal
import subprocess
import sys
import time
from pathlib import Path

import pytest

if sys.platform == "win32":
   pytest.skip("POSIX terminal integration", allow_module_level=True)

import pty
import termios


##########################################################
# Wait for a frame, including output split across reads. #
##########################################################
def expect(master: int, marker: bytes) -> None:
   output = bytearray()
   deadline = time.monotonic() + 10
   while marker not in output and time.monotonic() < deadline:
      if select.select([master], [], [], 1)[0]:
         output.extend(os.read(master, 65536))
   assert marker in output
   assert b"\x1b[2Jinjected" not in output


#######################################################
# Check the real process and both ways out of the UI. #
#######################################################
@pytest.mark.parametrize(("key", "code"), [(b"q", 0), (b"\x03", 130), (signal.SIGINT, 130), (signal.SIGTERM, 143), (signal.SIGHUP, 129), (signal.SIGQUIT, 131)])
def test_pager(tmp_path: Path, key: bytes | signal.Signals, code: int) -> None:
   path = tmp_path / "first input.md"
   path.write_text("# Read me\n\n🐈🐈🐈🐈🐈🐈🐈🐈100 columns\n\n" + "\n".join(f"Line {i}" for i in range(1, 101)) + "\n\n&#27;[2Jinjected\n", encoding="utf-8")
   master, slave = pty.openpty()
   try:
      termios.tcsetwinsize(slave, (15, 70))
      initial = termios.tcgetattr(slave)
      command = ["dotnet", "cli/bin/Debug/net10.0/mdv.dll"]
      if key == b"q":
         command.append("--tui")
      command.append(str(path))
      with subprocess.Popen(command, stdin=slave, stdout=slave, stderr=slave, env=dict(os.environ, TERM="xterm-256color")) as child:
         try:
            expect(master, b"Read me")
            for action, text in [(b"j", b"2/"), (b"k", b"1/"), (b"?", b"close help"), (b"G", b"close help"), (b"?", b"Read me"), (b"G", b"injected"), (b"g", b"Read me")]:
               os.write(master, action)
               expect(master, text)
            os.write(master, b"l")
            expect(master, b"\x1b[3;1H100 columns")
            os.write(master, b"h")
            expect(master, b"Read me")
            termios.tcsetwinsize(slave, (10, 40))
            child.send_signal(signal.SIGWINCH)
            expect(master, b"\x1b[10;1H\x1b[7m")
            if isinstance(key, bytes):
               os.write(master, key)
            else:
               child.send_signal(key)
            expect(master, b"\x1b[?25h\x1b[?1049l")
            assert child.wait(5) == code
            assert termios.tcgetattr(slave) == initial
         finally:
            if child.poll() is None:
               child.kill()
   finally:
      os.close(master)
      os.close(slave)


#########################################################
# Terminals without cursor controls receive plain text. #
#########################################################
def test_dumb_terminal(tmp_path: Path) -> None:
   path = tmp_path / "plain.md"
   path.write_text("# Plain text\n", encoding="utf-8")
   master, slave = pty.openpty()
   try:
      command = ["dotnet", "cli/bin/Debug/net10.0/mdv.dll", str(path)]
      result = subprocess.run(command, stdin=slave, stdout=slave, stderr=slave, env=dict(os.environ, TERM="dumb"), timeout=10, check=False)
      assert result.returncode == 0
      assert select.select([master], [], [], 2)[0]
      assert os.read(master, 1024).replace(b"\r\n", b"\n") == b"Plain text\n"
   finally:
      os.close(master)
      os.close(slave)


##################################################################
# Closing a controlling terminal also takes away the error pipe. #
##################################################################
def test_disconnect(tmp_path: Path) -> None:
   path = tmp_path / "notes.md"
   path.write_text("# Session\n", encoding="utf-8")
   master, slave = pty.openpty()
   try:
      termios.tcsetwinsize(slave, (15, 70))
      setup = "import fcntl, os, sys, termios; fcntl.ioctl(0, termios.TIOCSCTTY, 0); os.execvp('dotnet', sys.argv[1:])"
      command = [sys.executable, "-c", setup, "dotnet", "cli/bin/Debug/net10.0/mdv.dll", "--tui", str(path)]
      with subprocess.Popen(command, stdin=slave, stdout=slave, stderr=slave, start_new_session=True, env=dict(os.environ, TERM="xterm-256color")) as child:
         try:
            expect(master, b"Session")
            os.close(master)
            master = -1
            assert child.wait(5) == 129
         finally:
            if child.poll() is None:
               child.kill()
   finally:
      if master >= 0:
         os.close(master)
      os.close(slave)
