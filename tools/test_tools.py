import io
import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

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


class ApiFailureFallback(unittest.TestCase):
    def test_api_error_falls_back_to_commit_subjects(self):
        def boom(*_):
            raise SystemExit("release_notes: API error 500")
        with tempfile.TemporaryDirectory() as d, mock.patch.object(release_notes, "call_api", boom), \
                mock.patch.object(release_notes, "build_request", lambda ref: {}), \
                mock.patch.object(release_notes, "fallback_notes", lambda ref: "## Changes\n\n- x\n"), \
                mock.patch.dict(os.environ, {"ANTHROPIC_API_KEY": "k"}), mock.patch("sys.stderr", new_callable=io.StringIO) as err:
            out = os.path.join(d, "n.md")
            release_notes.main(["release_notes.py", "v1", out])
            self.assertEqual(open(out).read(), "## Changes\n\n- x\n")
            self.assertIn("warning", err.getvalue())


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


class CheckPackage(unittest.TestCase):
    def run_check(self, zip_name, version):
        import zipfile
        with tempfile.TemporaryDirectory() as d:
            z = os.path.join(d, zip_name)
            with zipfile.ZipFile(z, "w") as f:
                f.writestr("MCPPal/MCPPal.toc", "## Interface: 16001\r\n## Version: %s\r\n" % version)
                for n in ("Media/engraved/mcp.tga", "CREDITS.txt", "LICENSE"):
                    f.writestr("MCPPal/" + n, "x")
            script = os.path.join(os.path.dirname(__file__), "check_package.sh")
            return subprocess.run(["bash", script, z], capture_output=True, text=True)

    def test_packager_flavor_suffix_is_not_part_of_the_version(self):
        r = self.run_check("MCPPal-v1.0.0-forever.zip", "v1.0.0")
        self.assertEqual(r.returncode, 0, r.stdout)

    def test_version_mismatch_fails(self):
        r = self.run_check("MCPPal-v1.0.1-forever.zip", "v1.0.0")
        self.assertEqual(r.returncode, 1)


if __name__ == "__main__":
    unittest.main()
