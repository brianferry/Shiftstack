#!/usr/bin/env python3
"""Godot's own GDScript analyzer warnings, gathered through its language server.

The command line never prints analyzer warnings (unused variables, unsafe
access and the like), but the editor's language server publishes them. This
copies the project to a temporary folder (the real project.godot is never
touched), turns every warning on in the copy, starts a headless editor with
the LSP, opens each game script and collects the warnings. Prints JSON:
  [{"file", "line", "code", "message"}]
Usage: tools/quality/analyzer.py <godot binary> [project root]
"""

import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

DIRS = ["board", "battle", "game", "ui", "autoload"]
PORT = 6019
## Warnings worth having on. Off in the game's own project.godot.
WARNINGS = [
    "unused_variable", "unused_local_constant", "unused_private_class_variable",
    "unused_parameter", "unused_signal", "shadowed_variable",
    "shadowed_variable_base_class", "shadowed_global_identifier", "unreachable_code",
    "unreachable_pattern", "standalone_expression", "standalone_ternary",
    "incompatible_ternary", "untyped_declaration", "inferred_declaration",
    "unsafe_property_access", "unsafe_method_access", "unsafe_cast",
    "unsafe_call_argument", "unsafe_void_return", "return_value_discarded",
    "static_called_on_instance", "redundant_static_unload", "redundant_await",
    "assert_always_true", "assert_always_false", "integer_division",
    "narrowing_conversion", "int_as_enum_without_cast", "int_as_enum_without_match",
    "enum_variable_without_default", "deprecated_keyword", "confusable_identifier",
    "confusable_local_declaration", "confusable_local_usage", "inference_on_variant",
    "native_method_override", "get_node_default_without_onready",
    "onready_with_export", "missing_tool", "empty_file",
]
## Too noisy for this codebase's style: `:=` is the house style.
SKIP = {"INFERRED_DECLARATION"}


def copy_project(root: Path) -> Path:
    dst = Path(tempfile.mkdtemp(prefix="shiftstack-warn-"))
    ignore = shutil.ignore_patterns(".godot", "build", "out", ".git")
    shutil.copytree(root, dst / "p", ignore=ignore)
    with open(dst / "p" / "project.godot", "a", encoding="utf-8") as f:
        f.write("\n[debug]\n\n")
        for w in WARNINGS:
            f.write("gdscript/warnings/%s=1\n" % w)
    return dst / "p"


def send(sock: socket.socket, msg: dict) -> None:
    body = json.dumps(msg).encode()
    sock.sendall(b"Content-Length: %d\r\n\r\n" % len(body) + body)


def read_messages(sock: socket.socket, buf: bytearray, until: float) -> list[dict]:
    out = []
    sock.settimeout(0.5)
    while time.time() < until:
        try:
            chunk = sock.recv(65536)
            if not chunk:
                break
            buf.extend(chunk)
        except socket.timeout:
            pass
        while True:
            head_end = buf.find(b"\r\n\r\n")
            if head_end < 0:
                break
            length = 0
            for line in bytes(buf[:head_end]).decode().split("\r\n"):
                if line.lower().startswith("content-length:"):
                    length = int(line.split(":")[1])
            if len(buf) < head_end + 4 + length:
                break
            out.append(json.loads(bytes(buf[head_end + 4 : head_end + 4 + length])))
            del buf[: head_end + 4 + length]
        if out and out[-1].get("_done"):
            break
    return out


def main() -> None:
    godot = sys.argv[1]
    root = Path(sys.argv[2] if len(sys.argv) > 2 else ".").resolve()
    proj = copy_project(root)
    subprocess.run([godot, "--headless", "--path", str(proj), "--import"],
                   capture_output=True, timeout=600)
    editor = subprocess.Popen(
        [godot, "--headless", "--editor", "--path", str(proj), "--lsp-port", str(PORT)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        sock = None
        for _ in range(120):
            try:
                sock = socket.create_connection(("127.0.0.1", PORT), timeout=1)
                break
            except OSError:
                time.sleep(0.5)
        if sock is None:
            sys.exit("analyzer.py: the language server never opened")
        buf = bytearray()
        send(sock, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
            "processId": os.getpid(), "rootUri": proj.as_uri(), "capabilities": {}}})
        read_messages(sock, buf, time.time() + 5)
        send(sock, {"jsonrpc": "2.0", "method": "initialized", "params": {}})
        files = sorted(p for d in DIRS for p in (proj / d).rglob("*.gd"))
        found: dict[str, list] = {}
        for p in files:
            send(sock, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
                "textDocument": {"uri": p.as_uri(), "languageId": "gdscript", "version": 1,
                                 "text": p.read_text(encoding="utf-8")}}})
        deadline = time.time() + 30 + len(files)
        for msg in read_messages(sock, buf, deadline):
            if msg.get("method") == "textDocument/publishDiagnostics":
                found[msg["params"]["uri"]] = msg["params"]["diagnostics"]
        out = []
        for uri, diags in sorted(found.items()):
            rel = str(Path(uri.removeprefix("file://")).relative_to(proj))
            for dg in diags:
                m = re.match(r"\((\w+)\):\s*(.*)", dg["message"], re.S)
                code, text = (m.group(1), m.group(2)) if m else ("?", dg["message"])
                if dg.get("severity") != 2 or code in SKIP:
                    continue
                out.append({"file": rel, "line": dg["range"]["start"]["line"] + 1,
                            "code": code, "message": text})
        json.dump(out, sys.stdout, indent=1)
        print()
    finally:
        editor.terminate()
        editor.wait(timeout=30)
        shutil.rmtree(proj.parent, ignore_errors=True)


if __name__ == "__main__":
    main()
