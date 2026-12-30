"""Fail-closed approval gate. Never use the incoming branch as authority."""
import fnmatch
import hashlib
import json
import re
from pathlib import Path

EXACT = re.compile(r"[a-zA-Z0-9_-]+\Z")
LODS = ("near", "mid", "far")


def git_blob(path):
    data = path.read_bytes()
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


class ApprovalGate:
    def __init__(self, repo, verdicts=None):
        root = Path(repo)
        # Both files are trusted game-side inputs, never from drive/models.
        self.snapshot = json.loads((root / "tools/model_import/approved_snapshot.json").read_text())["models"]
        self.exact = {}
        self.reject = []
        doc = (root / "docs/APPROVED-MODELS.md").read_text()
        if verdicts is not None:
            doc += "\n" + Path(verdicts).read_text()
        fenced = False
        for line in doc.splitlines():
            if line.strip().startswith("```"):
                fenced = not fenced
                continue
            if fenced:
                continue
            m = re.match(r"^\s*[-*]\s+REJECT:\s*([^|]+)", line)
            if m:
                self.reject.append(m[1].strip())
            m = re.match(r"^\s*[-*]\s+APPROVE:\s*([^|]+)\|\s*folder:\s*([a-z_]+)", line)
            if m and EXACT.fullmatch(m[1].strip()):
                # A wildcard is never a live approval for a new variant.
                self.exact[m[1].strip()] = m[2]

    def problem(self, model_id, folder, source_folder):
        if not EXACT.fullmatch(model_id):
            return "invalid model id"
        if any(fnmatch.fnmatchcase(model_id, pat) for pat in self.reject):
            return "explicitly rejected in APPROVED-MODELS.md"
        entry = self.snapshot.get(model_id)
        if entry is not None:
            if entry["folder"] != folder:
                return "approved model belongs in a different folder"
            actual = {}
            for level in LODS:
                file = Path(source_folder) / (model_id + "_" + level + ".glb")
                if file.is_symlink():
                    return "symbolic links are not approved model files"
                if file.is_file():
                    actual[level] = git_blob(file)
            if actual != entry["blobs"]:
                return "model files differ from the recorded approved version"
            return ""
        if self.exact.get(model_id) != folder:
            return "no exact owner approval in APPROVED-MODELS.md or the recorded approval snapshot"
        # Later verdicts name a specific, immutable version. Reusing a name for
        # a different visual revision is forbidden; a new revision needs a new id.
        if any((Path(source_folder) / (model_id + "_" + level + ".glb")).is_symlink() for level in LODS):
            return "symbolic links are not approved model files"
        return ""
