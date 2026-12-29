#!/usr/bin/env python3
"""Build a privacy-conscious Markdown and ZIP handoff for a Godot project."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import re
import stat
import subprocess
import tempfile
import sys
import zipfile
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath
from typing import Iterable, Sequence

VERSION: str = "1.0.0"
DEFAULT_MD_LIMIT: int = 1_500_000
DEFAULT_FILE_LIMIT: int = 2_000_000
MAX_FILES: int = 20_000
MAX_ARCHIVE_BYTES: int = 250_000_000
EXCLUDED_DIRS: frozenset[str] = frozenset({".git", ".godot", "__pycache__", "android_build", "build", ".venv", "venv", "node_modules", ".pytest_cache", ".ssh", ".aws", ".gnupg", ".kube", ".docker", ".terraform", "secrets", "credentials"})
SENSITIVE_NAMES: frozenset[str] = frozenset({".env", ".netrc", ".npmrc", ".pypirc", "id_rsa", "id_ed25519", "id_ecdsa", "id_dsa", "credentials", "credentials.json", "credential.json", "service-account.json", "service_account.json", "secrets.json", "secrets.yaml", "secrets.yml", "secrets.toml", "secrets.ini", "dockerconfig.json", "kubeconfig"})
SENSITIVE_SUFFIXES: tuple[str, ...] = (".keystore", ".jks", ".p12", ".pfx", ".pem", ".key", ".der", ".crt", ".cer", ".mobileprovision")
SECRET_PATTERNS: tuple[tuple[re.Pattern[str], str], ...] = (
    (re.compile(r"""(?i)(["']?(?:api[_-]?key|client[_-]?secret|private[_-]?key|secret|password|token|aws_secret_access_key|github_token)["']?\s*[:=]\s*["']?)[^'"\s,;]+"""), r"\1[REDACTED]"),
    (re.compile(r"""(?i)(authorization\s*:\s*bearer\s+)[A-Za-z0-9._~+/=-]+"""), r"\1[REDACTED]"),
    (re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{10,})\b"), "[REDACTED TOKEN]"),
    (re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "[REDACTED AWS ACCESS KEY]"),
    (re.compile(r"""(?i)(-----BEGIN [A-Z ]*PRIVATE KEY-----)[\s\S]*?(-----END [A-Z ]*PRIVATE KEY-----)"""), r"\1\n[REDACTED PRIVATE KEY]\n\2"),
)
UNTYPED_VAR: re.Pattern[str] = re.compile(r"^\s*(?:@[\w.]+(?:\([^)]*\))?\s*)*var\s+[A-Za-z_]\w*\s*=(?!=|>)")
TEXT_SUFFIXES: frozenset[str] = frozenset({".gd", ".tscn", ".tres", ".godot", ".gdshader", ".cfg", ".ini", ".json", ".yaml", ".yml", ".toml", ".md", ".txt", ".py", ".sh", ".bat", ".ps1", ".xml", ".gradle", ".kt", ".java", ".cs", ".csv", ".import"})

@dataclass(frozen=True)
class ProjectFile:
    path: Path
    relative: str
    size: int
    sha256: str

def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def is_within(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False

def contains_symlink(path: Path, stop: Path) -> bool:
    absolute = Path(os.path.abspath(path))
    base = Path(os.path.abspath(stop))
    try:
        parts = absolute.relative_to(base).parts
        current = base
    except ValueError:
        parts = absolute.parts[1:]
        current = Path(absolute.anchor)
    for part in parts:
        current = current / part
        try:
            if current.is_symlink():
                return True
        except OSError:
            return True
    return False

def sensitive(path: Path) -> bool:
    name = path.name.lower()
    return (
        name in SENSITIVE_NAMES
        or name.startswith(".env.")
        or name.startswith(("credentials.", "credential.", "secrets."))
        or any(name.endswith(s) for s in SENSITIVE_SUFFIXES)
    )

def excluded(path: Path, root: Path) -> bool:
    parts = path.relative_to(root).parts
    if any(part.lower() in EXCLUDED_DIRS for part in parts[:-1]) or sensitive(path):
        return True
    return path.name.lower().endswith((".apk", ".aab", ".exe", ".dll", ".so", ".dylib"))

def redact(source: str) -> str:
    result = source
    for pattern, replacement in SECRET_PATTERNS:
        result = pattern.sub(replacement, result)
    return result

def sanitize_bytes(data: bytes) -> bytes:
    try:
        source = data.decode("utf-8")
    except UnicodeDecodeError:
        return data
    if "\x00" in source:
        return data
    return redact(source).encode("utf-8")

def read_limited(path: Path, limit: int) -> bytes:
    with path.open("rb") as stream:
        data = stream.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"Arquivo excede o limite de {limit} bytes: {path}")
    return data

def inventory(root: Path, file_limit: int) -> tuple[list[ProjectFile], list[str]]:
    result: list[ProjectFile] = []
    warnings: list[str] = []

    def record_walk_error(error: OSError) -> None:
        warnings.append(f"Falha ao percorrer diretório: {error}")

    for current, dirs, names in os.walk(root, topdown=True, followlinks=False, onerror=record_walk_error):
        folder = Path(current)
        kept: list[str] = []
        for name in sorted(dirs):
            candidate = folder / name
            if name.lower() in EXCLUDED_DIRS:
                continue
            if candidate.is_symlink():
                warnings.append(f"Diretório simbólico ignorado: {candidate.relative_to(root).as_posix()}")
            else:
                kept.append(name)
        dirs[:] = kept
        for name in sorted(names):
            path = folder / name
            rel = path.relative_to(root).as_posix()
            if rel.lower() == "handoff_manifest.json":
                warnings.append("Arquivo reservado pelo formato de repasse e ignorado: HANDOFF_MANIFEST.json")
                continue
            if excluded(path, root):
                continue
            if path.is_symlink() or contains_symlink(path, root):
                warnings.append(f"Link simbólico ou caminho com componente simbólico ignorado: {rel}")
                continue
            try:
                info = path.stat(follow_symlinks=False)
                if not stat.S_ISREG(info.st_mode):
                    continue
                if info.st_size > file_limit:
                    warnings.append(f"Arquivo grande ignorado ({info.st_size} bytes): {rel}")
                    continue
                digest = hashlib.sha256()
                with path.open("rb") as stream:
                    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                        digest.update(chunk)
                result.append(ProjectFile(path, rel, info.st_size, digest.hexdigest()))
                if len(result) >= MAX_FILES:
                    warnings.append(f"Limite máximo de {MAX_FILES} arquivos atingido.")
                    return result, warnings
            except OSError as exc:
                warnings.append(f"Falha ao inspecionar {rel}: {exc}")
    return result, warnings

def git_command(root: Path, args: Sequence[str]) -> tuple[str, str, int]:
    try:
        proc = subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=30, check=False)
        return proc.stdout, proc.stderr, proc.returncode
    except (OSError, subprocess.TimeoutExpired) as exc:
        return "", str(exc), 127

def git_state(root: Path) -> dict[str, str]:
    commands: tuple[tuple[str, list[str]], ...] = (
        ("branch", ["branch", "--show-current"]),
        ("commit", ["rev-parse", "HEAD"]),
        ("status", ["status", "--short"]),
        ("diff", ["diff", "--no-ext-diff", "--unified=3", "--", "."]),
    )
    state: dict[str, str] = {}
    for key, args in commands:
        out, err, code = git_command(root, args)
        state[key] = out if code == 0 else f"[indisponível: {err.strip() or code}]"
    return state

def untyped_gdscript(files: Iterable[ProjectFile]) -> list[str]:
    findings: list[str] = []
    for item in files:
        if item.path.suffix.lower() != ".gd":
            continue
        try:
            lines = item.path.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
        for number, line in enumerate(lines, 1):
            if UNTYPED_VAR.search(line):
                findings.append(f"{item.relative}:{number}: {line.strip()}")
    return findings

def append_budget(parts: list[str], text: str, remaining: list[int]) -> None:
    if remaining[0] <= 0:
        return
    raw = text.encode("utf-8")
    if len(raw) <= remaining[0]:
        parts.append(text)
        remaining[0] -= len(raw)
    else:
        marker = "\n[Relatório truncado: limite global de Markdown atingido.]\n"
        marker_bytes = marker.encode("utf-8")
        if remaining[0] <= len(marker_bytes):
            clipped = raw[:remaining[0]].decode("utf-8", errors="ignore")
            parts.append(clipped)
        else:
            payload_budget = remaining[0] - len(marker_bytes)
            clipped = raw[:payload_budget].decode("utf-8", errors="ignore")
            parts.append(clipped + marker)
        remaining[0] = 0

def diff_hunks(diff: str) -> list[str]:
    # Keep each file's complete unified diff together. This guarantees that
    # file metadata and every hunk remain attached and cannot be split apart.
    sections: list[str] = []
    current: list[str] = []
    preamble: list[str] = []
    for line in diff.splitlines(keepends=True):
        if line.startswith("diff --git "):
            if current:
                sections.append("".join(current))
            elif preamble:
                sections.append("".join(preamble))
                preamble = []
            current = [line]
        elif current:
            current.append(line)
        else:
            preamble.append(line)
    if current:
        sections.append("".join(current))
    elif preamble:
        sections.append("".join(preamble))
    return sections

def make_report(root: Path, files: list[ProjectFile], warnings: list[str], md_limit: int, full_files: bool, file_limit: int) -> str:
    state = git_state(root)
    parts: list[str] = []
    remaining: list[int] = [md_limit]
    append_budget(parts, "# Relatório de repasse — Mundo Desconhecido\n\n", remaining)
    append_budget(parts, f"- Ferramenta: {VERSION}\n- Data UTC: {datetime.now(timezone.utc).isoformat()}\n- Projeto: {root}\n- Arquivos: {len(files)}\n\n", remaining)
    append_budget(parts, "## Estado Git\n\n", remaining)
    for key in ("branch", "commit", "status"):
        append_budget(parts, f"### {key}\n\n~~~text\n{state[key].strip() or '(vazio)'}\n~~~\n\n", remaining)
    append_budget(parts, "## Inventário\n\n", remaining)
    for item in files:
        append_budget(parts, f"- {item.relative} — {item.size} bytes — SHA-256 {item.sha256}\n", remaining)
        if remaining[0] <= 0:
            break
    append_budget(parts, "\n## Variáveis GDScript possivelmente sem tipo\n\n", remaining)
    findings = untyped_gdscript(files)
    for finding in findings or ["Nenhuma ocorrência identificada pela regra heurística."]:
        append_budget(parts, f"- {redact(finding)}\n", remaining)
    append_budget(parts, "\n## Avisos\n\n", remaining)
    for warning in warnings or ["Nenhum aviso."]:
        append_budget(parts, f"- {warning}\n", remaining)
    append_budget(parts, "\n## Diff Git — hunks completos\n\n~~~diff\n", remaining)
    diff = redact(state["diff"])
    if diff.startswith("[indisponível:"):
        append_budget(parts, diff + "\n", remaining)
    else:
        for hunk in diff_hunks(diff):
            if len(hunk.encode("utf-8")) + 24 > remaining[0]:
                append_budget(parts, "\n[Próximo hunk omitido integralmente: limite restante insuficiente.]\n", remaining)
                break
            append_budget(parts, hunk, remaining)
    append_budget(parts, "~~~\n", remaining)
    if full_files:
        append_budget(parts, "\n## Conteúdo dos arquivos de texto\n\n", remaining)
        for item in files:
            if item.path.suffix.lower() not in TEXT_SUFFIXES and item.path.name not in {".gitignore", "project.godot"}:
                continue
            try:
                source = read_limited(item.path, file_limit).decode("utf-8")
            except (OSError, UnicodeDecodeError, ValueError):
                continue
            append_budget(parts, f"### {item.relative}\n\n~~~text\n{redact(source)}\n~~~\n\n", remaining)
            if remaining[0] <= 0:
                break
    return "".join(parts)

def validate_outputs(root: Path, report: Path, archive: Path) -> None:
    report_key = os.path.normcase(os.path.abspath(report))
    archive_key = os.path.normcase(os.path.abspath(archive))
    if report_key == archive_key:
        raise ValueError("--out e --zip-out não podem apontar para o mesmo arquivo.")
    for output in (report, archive):
        if is_within(output, root):
            raise ValueError(f"Saída não pode ficar dentro do projeto: {output}")
        if contains_symlink(output.parent, Path(output.parent.anchor)):
            raise ValueError(f"Caminho de saída contém componente simbólico: {output.parent}")
        if output.is_symlink():
            raise ValueError(f"Saída é link simbólico: {output}")
        if output.exists() and output.is_file():
            try:
                if output.stat().st_nlink > 1:
                    raise ValueError(f"Saída é um hardlink compartilhado; escolha outro caminho: {output}")
            except OSError as exc:
                raise ValueError(f"Não foi possível validar a saída {output}: {exc}") from exc
        output.parent.mkdir(parents=True, exist_ok=True)
    if report.exists() and archive.exists():
        try:
            if os.path.samefile(report, archive):
                raise ValueError("Relatório e ZIP apontam para o mesmo arquivo físico.")
        except OSError as exc:
            raise ValueError(f"Não foi possível comparar os arquivos de saída: {exc}") from exc

def create_archive(destination: Path, files: list[ProjectFile], root: Path, file_limit: int) -> dict[str, object]:
    entries: list[dict[str, object]] = []
    total_uncompressed_bytes = 0
    temp_fd, temp_name = tempfile.mkstemp(
        prefix=f".{destination.name}.",
        suffix=".tmp",
        dir=destination.parent,
    )
    os.close(temp_fd)
    temporary = Path(temp_name)
    try:
        with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            seen_paths: set[str] = set()
            for item in files:
                relative_path = PurePosixPath(item.relative)
                if (
                    not item.relative
                    or relative_path.is_absolute()
                    or relative_path.as_posix() != item.relative
                    or "\\" in item.relative
                    or any(part in {"..", "."} for part in relative_path.parts)
                    or (relative_path.parts and ":" in relative_path.parts[0])
                    or item.relative.casefold() == "handoff_manifest.json"
                    or item.relative.casefold() in seen_paths
                ):
                    raise RuntimeError(f"Caminho de entrada inválido ou duplicado no ZIP: {item.relative}")
                seen_paths.add(item.relative.casefold())
                if contains_symlink(item.path, root):
                    continue
                original_data = read_limited(item.path, file_limit)
                if sha256_bytes(original_data) != item.sha256:
                    raise RuntimeError(f"Arquivo mudou durante a geração: {item.relative}")
                data = sanitize_bytes(original_data)
                total_uncompressed_bytes += len(data)
                if total_uncompressed_bytes > MAX_ARCHIVE_BYTES:
                    raise RuntimeError(
                        f"Conteúdo do ZIP excede o limite total de {MAX_ARCHIVE_BYTES} bytes."
                    )
                digest = sha256_bytes(data)
                archive.writestr(item.relative, data)
                entries.append({"path": item.relative, "size": len(data), "sha256": digest})
            manifest = {
                "tool_version": VERSION,
                "created_at_utc": datetime.now(timezone.utc).isoformat(),
                "project": root.name,
                "entry_count": len(entries),
                "entries": entries,
                "hash_scope": "SHA-256 do conteúdo descompactado de cada entrada.",
            }
            manifest_data = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
            total_uncompressed_bytes += len(manifest_data)
            if total_uncompressed_bytes > MAX_ARCHIVE_BYTES:
                raise RuntimeError(
                    f"Conteúdo do ZIP excede o limite total de {MAX_ARCHIVE_BYTES} bytes."
                )
            archive.writestr("HANDOFF_MANIFEST.json", manifest_data)
        with zipfile.ZipFile(temporary, "r") as verification:
            bad_entry = verification.testzip()
            if bad_entry is not None:
                raise RuntimeError(f"Falha de integridade no ZIP, entrada corrompida: {bad_entry}")
            stored_manifest = json.loads(verification.read("HANDOFF_MANIFEST.json").decode("utf-8"))
            if stored_manifest.get("entry_count") != len(entries):
                raise RuntimeError("Manifesto do ZIP não corresponde à quantidade de entradas.")
            for entry in stored_manifest.get("entries", []):
                payload = verification.read(entry["path"])
                if hashlib.sha256(payload).hexdigest() != entry["sha256"]:
                    raise RuntimeError(f"Hash divergente no ZIP: {entry['path']}")
        archive_hasher = hashlib.sha256()
        with temporary.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                archive_hasher.update(chunk)
        archive_digest = archive_hasher.hexdigest()
        os.replace(temporary, destination)
        return {"entry_count": len(entries), "archive_sha256": archive_digest}
    finally:
        try:
            temporary.unlink()
        except FileNotFoundError:
            pass

def write_text_atomic(destination: Path, content: str) -> None:
    temp_fd, temp_name = tempfile.mkstemp(
        prefix=f".{destination.name}.",
        suffix=".tmp",
        dir=destination.parent,
    )
    temporary = Path(temp_name)
    try:
        with os.fdopen(temp_fd, "w", encoding="utf-8", newline="\n") as stream:
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, destination)
    finally:
        try:
            temporary.unlink()
        except FileNotFoundError:
            pass

def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Gera relatório Markdown e ZIP de repasse para projeto Godot.")
    parser.add_argument("--project", type=Path, default=Path.cwd())
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--zip-out", type=Path, default=None)
    parser.add_argument("--markdown-limit", type=int, default=DEFAULT_MD_LIMIT)
    parser.add_argument("--file-limit", type=int, default=DEFAULT_FILE_LIMIT)
    parser.add_argument("--full-files", action="store_true")
    return parser.parse_args(argv)

def main(argv: Sequence[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        root = Path(os.path.abspath(args.project.expanduser()))
        if not root.is_dir() or contains_symlink(root, Path(root.anchor)):
            raise ValueError(f"Projeto inválido ou caminho com componente simbólico: {root}")
        if args.markdown_limit < 4096 or args.file_limit < 1:
            raise ValueError("Limites inválidos: Markdown deve ser >= 4096 e arquivo >= 1 byte.")
        report = Path(os.path.abspath((args.out if args.out is not None else root.parent / f"{root.name}_AI_HANDOFF.md").expanduser()))
        archive = Path(os.path.abspath((args.zip_out if args.zip_out is not None else root.parent / f"{root.name}_AI_HANDOFF.zip").expanduser()))
        validate_outputs(root, report, archive)
        files, warnings = inventory(root, args.file_limit)
        report_text = make_report(root, files, warnings, args.markdown_limit, args.full_files, args.file_limit)
        write_text_atomic(report, report_text)
        info = create_archive(archive, files, root, args.file_limit)
        print(f"Relatório: {report}")
        print(f"ZIP: {archive}")
        print(f"Entradas: {info['entry_count']}")
        print(f"SHA-256 do ZIP: {info['archive_sha256']}")
        return 0
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile) as exc:
        print(f"ERRO: {exc}", file=sys.stderr)
        return 2

if __name__ == "__main__":
    raise SystemExit(main())
