#!/usr/bin/env python3
"""Regression coverage for the advisory UX error-copy audit."""

import importlib.util
import pathlib
import tempfile
import unittest
from unittest.mock import patch

MODULE_PATH = pathlib.Path(__file__).with_name("audit_ux_messages.py")
spec = importlib.util.spec_from_file_location("audit_ux_messages", MODULE_PATH)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class ErrorCopyAuditTest(unittest.TestCase):
    def test_detects_missing_recovery_and_technical_vocabulary(self):
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory)
            (path / "es.yml").write_text(
                "es:\n  admin:\n    demo:\n"
                "      save_error: 'Error del servidor al guardar'\n"
                "      network_error: 'No se pudo conectar. Comprueba la conexión e inténtalo nuevamente.'\n",
                encoding="utf-8",
            )
            with patch.object(audit, "LOCALE_DIR", path):
                scanned, findings = audit.error_copy_findings()
            self.assertEqual(scanned["es"], 2)
            self.assertEqual(len(findings), 1)
            self.assertIn("technical", findings[0][3])
            self.assertIn("review recovery instruction", findings[0][3])

    def test_allows_short_contextual_validation_and_actionable_message(self):
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory)
            (path / "es.yml").write_text(
                "es:\n  errors:\n    messages:\n      invalid: no es válido\n"
                "  admin:\n    demo:\n"
                "      save_error: 'No se guardó. Revisa los campos e inténtalo nuevamente.'\n",
                encoding="utf-8",
            )
            with patch.object(audit, "LOCALE_DIR", path):
                scanned, findings = audit.error_copy_findings()
            self.assertEqual(scanned["es"], 1)
            self.assertEqual(findings, [])

    def test_flags_blame_or_excessive_apology_without_blocking_build(self):
        self.assertIsNotNone(audit.FORBIDDEN_TONE.search("Oops, sorry"))
        self.assertIsNotNone(audit.TECHNICAL_WORDING.search("backend"))
        self.assertIsNone(audit.TECHNICAL_WORDING.search("Revisa tus datos"))


if __name__ == "__main__":
    unittest.main()
