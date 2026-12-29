from __future__ import annotations

import hashlib
import json
import os
import tempfile
import unittest
import zipfile
from unittest.mock import patch
from pathlib import Path

import scripts.build_ai_handoff as handoff


class RedactionTests(unittest.TestCase):
    def test_redacts_json_and_ini_secrets(self) -> None:
        source = '{"api_key": "abc123", "private_key": "secret-value"}\npassword = plain-text'
        result = handoff.redact(source)
        self.assertNotIn("abc123", result)
        self.assertNotIn("secret-value", result)
        self.assertNotIn("plain-text", result)
        self.assertIn("[REDACTED]", result)

    def test_redacts_bearer_provider_tokens_and_aws_key(self) -> None:
        source = (
            "Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.secret.signature\n"
            "ghp_abcdefghijklmnopqrstuvwxyz123456\n"
            "AKIA1234567890ABCDEF"
        )
        result = handoff.redact(source)
        for secret in (
            "eyJhbGciOiJIUzI1NiJ9.secret.signature",
            "ghp_abcdefghijklmnopqrstuvwxyz123456",
            "AKIA1234567890ABCDEF",
        ):
            self.assertNotIn(secret, result)

    def test_redacts_private_key_body(self) -> None:
        result = handoff.redact(
            "-----BEGIN RSA PRIVATE KEY-----\nprivate-material\n-----END RSA PRIVATE KEY-----"
        )
        self.assertNotIn("private-material", result)
        self.assertIn("[REDACTED PRIVATE KEY]", result)

    def test_sanitizes_extensionless_utf8_text(self) -> None:
        sanitized = handoff.sanitize_bytes(b"client_secret: hidden-value")
        self.assertNotIn(b"hidden-value", sanitized)
        self.assertIn(b"[REDACTED]", sanitized)

    def test_preserves_binary_bytes(self) -> None:
        payload = b"binary\x00secret-value"
        self.assertEqual(handoff.sanitize_bytes(payload), payload)

    def test_sensitive_names_and_suffixes(self) -> None:
        for name in (
            ".env", ".env.local", "credentials.json", "service-account.json",
            "secrets.toml", "identity.pem", "release.keystore",
        ):
            self.assertTrue(handoff.sensitive(Path(name)), name)


class FilesystemTests(unittest.TestCase):
    def test_read_limited_accepts_limit_and_rejects_over_limit(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "sample.txt"
            path.write_bytes(b"1234")
            self.assertEqual(handoff.read_limited(path, 4), b"1234")
            with self.assertRaises(ValueError):
                handoff.read_limited(path, 3)

    def test_inventory_excludes_private_and_generated_files(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "project.godot").write_text("config", encoding="utf-8")
            (root / ".env.local").write_text("API_KEY=secret", encoding="utf-8")
            (root / "credentials.json").write_text('{"token":"secret"}', encoding="utf-8")
            (root / ".godot").mkdir()
            (root / ".godot" / "cache.bin").write_bytes(b"cache")
            (root / "secrets").mkdir()
            (root / "secrets" / "private.dat").write_bytes(b"private")
            (root / ".aws").mkdir()
            (root / ".aws" / "credentials").write_text("secret", encoding="utf-8")
            files, _warnings = handoff.inventory(root, 1024)
            paths = {item.relative for item in files}
            self.assertEqual(paths, {"project.godot"})

    def test_inventory_skips_files_over_configured_limit(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "small.txt").write_text("ok", encoding="utf-8")
            (root / "large.txt").write_text("too large", encoding="utf-8")
            files, warnings = handoff.inventory(root, 4)
            self.assertEqual({item.relative for item in files}, {"small.txt"})
            self.assertTrue(any("Arquivo grande ignorado" in warning for warning in warnings))

    def test_inventory_reserves_manifest_name(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "HANDOFF_MANIFEST.json").write_text("not a manifest", encoding="utf-8")
            (root / "scene.tscn").write_text("[gd_scene]", encoding="utf-8")
            files, warnings = handoff.inventory(root, 1024)
            self.assertEqual({item.relative for item in files}, {"scene.tscn"})
            self.assertTrue(any("reservado" in warning for warning in warnings))

    def test_inventory_skips_symlink_files(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            target = root / "target.txt"
            target.write_text("safe", encoding="utf-8")
            link = root / "link.txt"
            try:
                link.symlink_to(target)
            except (OSError, NotImplementedError):
                self.skipTest("Criação de link simbólico indisponível neste sistema")
            files, warnings = handoff.inventory(root, 1024)
            self.assertEqual({item.relative for item in files}, {"target.txt"})
            self.assertTrue(any("simbólico" in warning for warning in warnings))

    def test_append_budget_never_exceeds_utf8_byte_limit(self) -> None:
        parts: list[str] = []
        remaining = [19]
        handoff.append_budget(parts, "áéíóú" * 20, remaining)
        self.assertLessEqual(len("".join(parts).encode("utf-8")), 19)

    def test_diff_sections_keep_file_metadata_and_hunks_together(self) -> None:
        diff = (
            "diff --git a/a.gd b/a.gd\nindex 1..2 100644\n"
            "@@ -1 +1 @@\n-old\n+new\n"
            "diff --git a/b.gd b/b.gd\nindex 3..4 100644\n"
            "@@ -1 +1 @@\n-x\n+y\n"
        )
        sections = handoff.diff_hunks(diff)
        self.assertEqual(len(sections), 2)
        self.assertTrue(sections[0].startswith("diff --git a/a.gd"))
        self.assertIn("@@ -1 +1 @@", sections[0])
        self.assertTrue(sections[1].startswith("diff --git a/b.gd"))


class CommandIntegrationTests(unittest.TestCase):
    def test_main_creates_report_and_safe_archive(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder)
            root = base / "godot-project"
            root.mkdir()
            (root / "project.godot").write_text("config_version=5\\n", encoding="utf-8")
            (root / ".env").write_text("API_KEY=should-not-ship", encoding="utf-8")
            (root / "settings.json").write_text('{"api_key":"secret-value"}', encoding="utf-8")
            report = base / "handoff.md"
            archive_path = base / "handoff.zip"
            exit_code = handoff.main([
                "--project", str(root),
                "--out", str(report),
                "--zip-out", str(archive_path),
            ])
            self.assertEqual(exit_code, 0)
            self.assertTrue(report.is_file())
            self.assertTrue(archive_path.is_file())
            report_text = report.read_text(encoding="utf-8")
            self.assertIn("Relatório de repasse", report_text)
            with zipfile.ZipFile(archive_path) as archive:
                names = set(archive.namelist())
                self.assertIn("project.godot", names)
                self.assertIn("settings.json", names)
                self.assertNotIn(".env", names)
                self.assertNotIn("secret-value", archive.read("settings.json").decode("utf-8"))
                self.assertIsNone(archive.testzip())

    def test_full_report_redacts_secrets_in_gdscript_findings(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source = root / "settings.gd"
            source.write_text('var api_key = "gd-secret-value"\\n', encoding="utf-8")
            stat_result = source.stat()
            item = handoff.ProjectFile(
                source, "settings.gd", stat_result.st_size,
                hashlib.sha256(source.read_bytes()).hexdigest(),
            )
            git = {"branch": "test", "commit": "abc123", "status": "", "diff": ""}
            with patch.object(handoff, "git_state", return_value=git):
                report = handoff.make_report(root, [item], [], 4096, False, 4096)
            self.assertNotIn("gd-secret-value", report)
            self.assertIn("[REDACTED]", report)

    def test_full_report_redacts_text_files(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source = root / "settings.json"
            source.write_text('{"api_key":"report-secret"}', encoding="utf-8")
            stat_result = source.stat()
            item = handoff.ProjectFile(
                source, "settings.json", stat_result.st_size,
                hashlib.sha256(source.read_bytes()).hexdigest(),
            )
            git = {
                "branch": "test",
                "commit": "abc123",
                "status": "",
                "diff": "",
            }
            with patch.object(handoff, "git_state", return_value=git):
                report = handoff.make_report(root, [item], [], 4096, True, 4096)
            self.assertNotIn("report-secret", report)
            self.assertIn("[REDACTED]", report)

    def test_main_rejects_invalid_limits_without_creating_outputs(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder)
            root = base / "project"
            root.mkdir()
            report = base / "report.md"
            archive_path = base / "archive.zip"
            exit_code = handoff.main([
                "--project", str(root),
                "--out", str(report),
                "--zip-out", str(archive_path),
                "--markdown-limit", "10",
            ])
            self.assertEqual(exit_code, 2)
            self.assertFalse(report.exists())
            self.assertFalse(archive_path.exists())


class OutputAndArchiveTests(unittest.TestCase):
    def test_rejects_output_inside_project(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "project"
            root.mkdir()
            with self.assertRaises(ValueError):
                handoff.validate_outputs(root, root / "report.md", Path(folder) / "out.zip")

    def test_rejects_symlink_output_when_supported(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder)
            root = base / "project"
            root.mkdir()
            target = base / "target.txt"
            target.write_text("preserve", encoding="utf-8")
            link = base / "report.md"
            try:
                link.symlink_to(target)
            except (OSError, NotImplementedError):
                self.skipTest("Criação de link simbólico indisponível neste sistema")
            with self.assertRaises(ValueError):
                handoff.validate_outputs(root, link, base / "archive.zip")
            self.assertEqual(target.read_text(encoding="utf-8"), "preserve")

    def test_rejects_symlink_output_parent_when_supported(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder)
            root = base / "project"
            root.mkdir()
            real_dir = base / "real"
            real_dir.mkdir()
            link_dir = base / "linked"
            try:
                link_dir.symlink_to(real_dir, target_is_directory=True)
            except (OSError, NotImplementedError):
                self.skipTest("Criação de link simbólico de diretório indisponível neste sistema")
            with self.assertRaises(ValueError):
                handoff.validate_outputs(root, link_dir / "report.md", base / "archive.zip")

    def test_rejects_same_output_path(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "project"
            root.mkdir()
            same = Path(folder) / "same.out"
            with self.assertRaises(ValueError):
                handoff.validate_outputs(root, same, same)

    def test_rejects_hardlinked_output_when_supported(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "project"
            root.mkdir()
            first = Path(folder) / "first.out"
            second = Path(folder) / "second.out"
            first.write_text("preserve", encoding="utf-8")
            try:
                os.link(first, second)
            except (OSError, NotImplementedError):
                self.skipTest("Hardlinks indisponíveis neste sistema")
            with self.assertRaises(ValueError):
                handoff.validate_outputs(root, first, Path(folder) / "archive.zip")
            self.assertEqual(second.read_text(encoding="utf-8"), "preserve")

    def test_atomic_report_write_replaces_existing_file(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            destination = Path(folder) / "report.md"
            destination.write_text("old report", encoding="utf-8")
            handoff.write_text_atomic(destination, "new report\n")
            self.assertEqual(destination.read_text(encoding="utf-8"), "new report\n")

    def test_archive_rejects_unsafe_entry_paths(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "project"
            root.mkdir()
            source = root / "source.txt"
            source.write_text("safe", encoding="utf-8")
            stat_result = source.stat()
            digest = hashlib.sha256(source.read_bytes()).hexdigest()
            destination = Path(folder) / "existing.zip"
            destination.write_bytes(b"preserve")
            for unsafe in ("../escape.txt", "/absolute.txt", "folder\\\\file.txt", "C:/drive.txt", "HANDOFF_MANIFEST.json"):
                item = handoff.ProjectFile(source, unsafe, stat_result.st_size, digest)
                with self.subTest(path=unsafe):
                    with self.assertRaises(RuntimeError):
                        handoff.create_archive(destination, [item], root, 4096)
                    self.assertEqual(destination.read_bytes(), b"preserve")

    def test_archive_failure_preserves_previous_destination(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "project"
            root.mkdir()
            source = root / "large.txt"
            source.write_text("payload", encoding="utf-8")
            stat_result = source.stat()
            item = handoff.ProjectFile(
                source, "large.txt", stat_result.st_size,
                hashlib.sha256(source.read_bytes()).hexdigest(),
            )
            destination = Path(folder) / "existing.zip"
            destination.write_bytes(b"previous archive")
            with patch.object(handoff, "MAX_ARCHIVE_BYTES", 1):
                with self.assertRaises(RuntimeError):
                    handoff.create_archive(destination, [item], root, 4096)
            self.assertEqual(destination.read_bytes(), b"previous archive")
            self.assertEqual(list(Path(folder).glob(".existing.zip.*.tmp")), [])

    def test_archive_manifest_hashes_and_redaction(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "project"
            root.mkdir()
            source = root / "settings.json"
            source.write_text('{"api_key":"do-not-export"}', encoding="utf-8")
            stat = source.stat()
            item = handoff.ProjectFile(
                source, "settings.json", stat.st_size,
                hashlib.sha256(source.read_bytes()).hexdigest(),
            )
            archive_path = Path(folder) / "handoff.zip"
            info = handoff.create_archive(archive_path, [item], root, 4096)
            self.assertEqual(info["entry_count"], 1)
            with zipfile.ZipFile(archive_path) as archive:
                payload = archive.read("settings.json").decode("utf-8")
                manifest = json.loads(archive.read("HANDOFF_MANIFEST.json"))
                self.assertNotIn("do-not-export", payload)
                self.assertEqual(manifest["entry_count"], 1)
                self.assertEqual(
                    hashlib.sha256(payload.encode("utf-8")).hexdigest(),
                    manifest["entries"][0]["sha256"],
                )
                self.assertIsNone(archive.testzip())


if __name__ == "__main__":
    unittest.main()
