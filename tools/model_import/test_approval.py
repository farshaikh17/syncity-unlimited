"""Regression tests for the approval boundary and real importer CLI."""
import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from approval import ApprovalGate, git_blob


class ImportApprovalTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.repo = root / "game"
        self.source = root / "drive"
        self.models = self.source / "assets/models/owner/homes"
        self.models.mkdir(parents=True)
        self.tool = self.repo / "tools/model_import"
        self.tool.mkdir(parents=True)
        (self.repo / "docs").mkdir()
        self.doc = self.repo / "docs/APPROVED-MODELS.md"
        self.doc.write_text("- APPROVE: exact_v2 | folder: homes | catalogue: none\n"
                            "- APPROVE: batch_* | folder: homes | catalogue: none\n"
                            "- APPROVE: rejected_v2 | folder: homes | catalogue: none\n"
                            "- REJECT: rejected_*\n")
        for mid in ("exact_v2", "batch_new_v3", "unknown", "rejected_v2", "pinned_v2"):
            for level in ("near", "far"):
                (self.models / f"{mid}_{level}.glb").write_bytes(b"test")
        self.snapshot = self.tool / "approved_snapshot.json"
        self.snapshot.write_text(json.dumps({"models":{"pinned_v2":{"folder":"homes", "blobs":{
            level:git_blob(self.models / f"pinned_v2_{level}.glb") for level in ("near","far")}}}}))
        (self.tool / "not_approved.txt").write_text("")
        (self.tool / "handled_by_hand.txt").write_text("")

    def test_explicit_gate(self):
        gate = ApprovalGate(self.repo)
        self.assertEqual(gate.problem("exact_v2", "homes", self.models), "")
        self.assertEqual(gate.problem("pinned_v2", "homes", self.models), "")
        for mid in ("batch_new_v3", "unknown", "rejected_v2", "exact_v3"):
            self.assertTrue(gate.problem(mid, "homes", self.models), mid)
        self.assertTrue(gate.problem("exact_v2", "shops", self.models))

    def test_changed_approved_bytes_and_added_lod_are_denied(self):
        gate = ApprovalGate(self.repo)
        (self.models / "pinned_v2_far.glb").write_bytes(b"replacement")
        self.assertIn("differ", gate.problem("pinned_v2", "homes", self.models))
        (self.models / "pinned_v2_far.glb").write_bytes(b"test")
        (self.models / "pinned_v2_mid.glb").write_bytes(b"unreviewed")
        self.assertIn("differ", gate.problem("pinned_v2", "homes", self.models))

    def test_missing_authority_fails_closed(self):
        self.snapshot.unlink()
        with self.assertRaises(FileNotFoundError):
            ApprovalGate(self.repo)

    def test_importer_rejects_unknown_before_copy(self):
        # A source-side approval document has no authority.
        (self.source / "docs").mkdir()
        (self.source / "docs/APPROVED-MODELS.md").write_text("- APPROVE: unknown | folder: homes\n")
        script = Path(__file__).with_name("import_models.py")
        result = subprocess.run([sys.executable, str(script), "--source", str(self.source), "--repo", str(self.repo)],
                                text=True, capture_output=True, check=True)
        self.assertIn("unknown`: not approved", result.stdout)
        self.assertIn("batch_new_v3`: not approved", result.stdout)
        self.assertIn("rejected_v2`: not approved", result.stdout)
        self.assertFalse((self.repo / "assets/models/owner/homes/unknown_near.glb").exists())
        self.assertFalse((self.repo / "assets/models/owner/homes/batch_new_v3_near.glb").exists())
        self.assertIn("exact_v2`: the near file", result.stdout)


if __name__ == "__main__":
    unittest.main()
