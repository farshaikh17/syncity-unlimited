"""Regression tests for the approval boundary and real importer CLI."""
import json
import subprocess
import sys
import struct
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

    def test_live_verdict_exact_only_and_reject_overrides_snapshot(self):
        doc = Path(self.temp.name) / "verdicts.md"
        doc.write_text("- APPROVE: fresh_v2 | folder: homes\n"
                       "- APPROVE: fresh_batch_* | folder: homes\n"
                       "- REJECT: pinned_v2\n"
                       "```markdown\n- APPROVE: example_v2 | folder: homes\n```\n")
        gate = ApprovalGate(self.repo, doc)
        self.assertEqual(gate.problem("fresh_v2", "homes", self.models), "")
        self.assertTrue(gate.problem("fresh_batch_new", "homes", self.models))
        self.assertTrue(gate.problem("pinned_v2", "homes", self.models))
        self.assertTrue(gate.problem("example_v2", "homes", self.models))

    def test_approved_model_imports_once(self):
        # Minimal GLB with a real position buffer and triangle.
        data = struct.pack("<9f", 0, 0, 0, 8, 0, 0, 0, 4, 8)
        body = {"asset":{"version":"2.0"}, "buffers":[{"byteLength":len(data)}],
                "bufferViews":[{"buffer":0,"byteLength":len(data),"target":34962}],
                "accessors":[{"bufferView":0,"componentType":5126,"count":3,"type":"VEC3",
                              "min":[0,0,0],"max":[8,4,8]}],
                "meshes":[{"primitives":[{"attributes":{"POSITION":0}}]}],
                "nodes":[{"mesh":0}],"scenes":[{"nodes":[0]}],"scene":0}
        js = json.dumps(body).encode()
        js += b" " * (-len(js) % 4)
        raw = struct.pack("<4sII", b"glTF", 2, 12+8+len(js)+8+len(data))
        raw += struct.pack("<II",len(js),0x4E4F534A)+js+struct.pack("<II",len(data),0x004E4942)+data
        for mid in ("exact_v2", "batch_new_v3"):
            for lod in ("near", "far"):
                (self.models / f"{mid}_{lod}.glb").write_bytes(raw)
        (self.models / "exact_v2_near_untrusted.gd").write_text("extends Node")
        args = [sys.executable, str(Path(__file__).with_name("import_models.py")), "--source", str(self.source), "--repo", str(self.repo)]
        one = subprocess.check_output(args,text=True)
        self.assertIn("Added and connected (1)",one)
        models = self.repo / "assets/models/owner/homes"
        self.assertTrue((models/"exact_v2.model.json").is_file())
        self.assertFalse((models/"batch_new_v3_near.glb").exists())
        self.assertFalse((models/"exact_v2_near_untrusted.gd").exists())
        two = subprocess.check_output(args,text=True)
        self.assertIn("Added and connected (0)",two)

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
