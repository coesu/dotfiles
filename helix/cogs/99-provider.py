#!/usr/bin/env python3
"""Non-blocking Claude Code provider used by the Helix 99 Steel cog.

The Steel side owns request/range tracking.  This helper only builds the same
context as the Neovim plugin, runs Claude Code in print mode, and atomically
publishes a replacement or an error for the editor to pick up.
"""

from __future__ import annotations

import argparse
import ctypes
import os
from pathlib import Path
import re
import shlex
import signal
import subprocess
import sys
import tempfile


def _write_atomic(path: Path, value: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(value)
        os.replace(temporary, path)
    finally:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass


def _read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return ""


def _location(text: str, offset: int) -> tuple[int, int]:
    prefix = text[:offset]
    return prefix.count("\n") + 1, len(prefix.rsplit("\n", 1)[-1]) + 1


def _agent_context(file_path: Path, cwd: Path) -> list[str]:
    try:
        directory = file_path.resolve().parent
        root = cwd.resolve()
        directory.relative_to(root)
    except (OSError, ValueError):
        return []

    found: list[str] = []
    while True:
        candidate = directory / "AGENT.md"
        if candidate.is_file():
            found.append(candidate.read_text(encoding="utf-8"))
        if directory == root:
            break
        directory = directory.parent
    return found


def _rule_context(cwd: Path, directions: str) -> list[str]:
    candidates: list[Path] = []
    for relative in ("scratch/cursor/rules", "scratch/custom_rules"):
        directory = cwd / relative
        if directory.is_dir():
            candidates.extend(sorted(directory.glob("*.md")))
            candidates.extend(sorted(directory.glob("*.mdc")))

    requested = {
        token[1:].rstrip(",.;:!?)\"]}")
        for token in re.findall(r"@\S+", directions)
    }
    result: list[str] = []
    for path in candidates:
        try:
            relative = str(path.relative_to(cwd))
        except ValueError:
            relative = str(path)
        aliases = {str(path), relative, path.name, path.stem}
        if aliases.isdisjoint(requested):
            continue
        name = path.stem
        result.append(f"<{name}>\n{path.read_text(encoding='utf-8')}\n</{name}>")
    return result


def _build_prompt(
    mode: str,
    file_path: Path,
    document: str,
    selected: str,
    start: int,
    end: int,
    directions: str,
    cwd: Path,
) -> str:
    start_line, start_column = _location(document, start)
    end_line, end_column = _location(document, end)
    range_text = (
        f"{start_line}:{start_column} to {end_line}:{end_column} "
        f"(character offsets {start}..{end})"
    )

    sections = [
        "You are a software engineering assistant meant to create robust and canonical code.",
    ]
    sections.extend(_agent_context(file_path, cwd))
    sections.extend(_rule_context(cwd, directions))

    if mode == "function":
        action = """
You have been given a function change.
Create the complete replacement for the function.
If the function already contains contents, use those as context.
Check the contents of the file for helper functions and surrounding context.
If there are DIRECTIONS, follow them when changing this function. Do not deviate.
""".strip()
    else:
        action = """
You receive a selection from an editor that you need to replace with new code.
The selection may contain notes; incorporate those notes every time.
Consider the surrounding file and what the selected code is supposed to implement.
""".strip()

    if directions.strip():
        sections.append(f"<DIRECTIONS>\n{directions}\n</DIRECTIONS>")
    sections.extend(
        [
            action,
            f"<Location><File>{file_path}</File><Range>{range_text}</Range></Location>",
            f"<SELECTION_CONTENT>\n{selected}\n</SELECTION_CONTENT>",
            f"<FILE_CONTAINING_SELECTION>\n{document}\n</FILE_CONTAINING_SELECTION>",
            """
Return only the exact replacement text for SELECTION_CONTENT.
Do not use Markdown fences. Do not explain the answer. Do not edit any file.
Preserve the surrounding code by returning neither text before the range nor text after it.
""".strip(),
        ]
    )
    return "\n\n".join(section for section in sections if section)


def _provider_command(model: str) -> list[str]:
    configured = os.environ.get("EVIL_HELIX_99_PROVIDER", "claude")
    command = shlex.split(configured)
    if not command:
        raise RuntimeError("EVIL_HELIX_99_PROVIDER is empty")
    normalized_model = model.split("/", 1)[-1]
    return command + [
        "-p",
        "--model",
        normalized_model,
        "--tools",
        "",
        "--no-session-persistence",
        "--output-format",
        "text",
    ]


def _parent_death_signal() -> None:
    """Ask Linux to terminate Claude if this helper is force-killed."""
    if not sys.platform.startswith("linux"):
        return
    libc = ctypes.CDLL(None)
    pr_set_pdeathsig = 1
    libc.prctl(pr_set_pdeathsig, signal.SIGTERM)


def _clean_response(response: str) -> str:
    response = response.rstrip("\n")
    lines = response.splitlines()
    if len(lines) >= 2 and lines[0].strip().startswith("```") and lines[-1].strip() == "```":
        response = "\n".join(lines[1:-1])
    return response


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("request_dir", type=Path)
    parser.add_argument("model")
    parser.add_argument("cwd", type=Path)
    parser.add_argument("file_path", type=Path)
    parser.add_argument("mode", choices=("function", "visual"))
    parser.add_argument("start", type=int)
    parser.add_argument("end", type=int)
    args = parser.parse_args()

    request_dir = args.request_dir
    document = _read(request_dir / "document")
    directions = _read(request_dir / "directions")
    if not (0 <= args.start <= args.end <= len(document)):
        _write_atomic(request_dir / "error", "captured editor range is invalid")
        _write_atomic(request_dir / "status", "error\n")
        return 2

    selected = document[args.start : args.end]
    prompt = _build_prompt(
        args.mode,
        args.file_path,
        document,
        selected,
        args.start,
        args.end,
        directions,
        args.cwd,
    )
    _write_atomic(request_dir / "prompt", prompt)
    prompt_log = os.environ.get("EVIL_HELIX_99_PROMPT_LOG")
    if prompt_log:
        _write_atomic(Path(prompt_log), prompt)

    log_path = Path(os.environ.get("EVIL_HELIX_99_LOG", "/tmp/nvim.99.debug"))
    try:
        command = _provider_command(args.model)
        process = subprocess.Popen(
            command,
            cwd=args.cwd,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            preexec_fn=_parent_death_signal if sys.platform.startswith("linux") else None,
        )
        _write_atomic(request_dir / "provider.pid", f"{process.pid}\n")
        stdout, stderr = process.communicate(prompt)
        with log_path.open("a", encoding="utf-8") as log:
            log.write(f"99 request {request_dir.name}: {' '.join(command)}\n")
            if stderr:
                log.write(stderr)
                if not stderr.endswith("\n"):
                    log.write("\n")
        if process.returncode != 0:
            message = stderr.strip() or f"provider exited with status {process.returncode}"
            _write_atomic(request_dir / "error", message)
            _write_atomic(request_dir / "status", "error\n")
            return process.returncode or 1
        _write_atomic(request_dir / "response", _clean_response(stdout))
        _write_atomic(request_dir / "status", "ok\n")
        return 0
    except Exception as error:  # keep failures visible in Helix and the debug log
        message = f"{type(error).__name__}: {error}"
        try:
            with log_path.open("a", encoding="utf-8") as log:
                log.write(f"99 request {request_dir.name}: {message}\n")
        except OSError:
            pass
        _write_atomic(request_dir / "error", message)
        _write_atomic(request_dir / "status", "error\n")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
