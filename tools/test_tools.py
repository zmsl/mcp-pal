import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import cf_upload  # noqa: E402
import release_notes  # noqa: E402


class ReleaseNotesFallback(unittest.TestCase):
    def test_bullets_since_previous_tag(self):
        with tempfile.TemporaryDirectory() as d:
            def g(*a):
                subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *a], cwd=d, check=True, capture_output=True)
            g("init", "-q")
            for s in ("a", "b"):
                g("commit", "-q", "--allow-empty", "-m", s)
            g("tag", "v0.1.0")
            g("commit", "-q", "--allow-empty", "-m", "c")
            run = lambda *a: subprocess.run(["git", *a], cwd=d, check=True, capture_output=True, text=True).stdout
            self.assertEqual(release_notes.fallback_notes("HEAD", run), "## Changes\n\n- c\n")
            g("tag", "v0.2.0")
            os.environ.pop("ANTHROPIC_API_KEY", None)
            # no previous tag before the first one: every commit is listed
            out = release_notes.fallback_notes("v0.1.0", run)
            self.assertIn("- a", out)
            self.assertIn("- b", out)


class CfUpload(unittest.TestCase):
    def test_metadata(self):
        m = cf_upload.metadata({"body": "x", "tag_name": "v1", "prerelease": False}, 123)
        self.assertEqual(m["gameVersions"], [123])
        self.assertEqual(m["releaseType"], "release")
        self.assertEqual(cf_upload.metadata({"body": "x", "tag_name": "v1", "prerelease": True}, 123)["releaseType"], "beta")

    def test_version_id(self):
        versions = [
            {"id": 1, "name": "1.60.1", "gameVersionTypeID": 1},
            {"id": 2, "name": "1.60.1", "gameVersionTypeID": 88568},
            {"id": 3, "name": "1.60.0", "gameVersionTypeID": 88568},
        ]
        self.assertEqual(cf_upload.version_id(versions), 2)


if __name__ == "__main__":
    unittest.main()
