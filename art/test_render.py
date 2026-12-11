import pathlib, tempfile, unittest
from PIL import Image
import render_icons as R

ROOT = pathlib.Path(__file__).resolve().parent.parent
COMMITTED = ROOT / "src/MCPPal/Media"


def expected():
    names = {f"{s}/{h}.tga": (64, 64) for s in R.STYLES for h in R.SHAPES}
    names["border.tga"] = (512, 128)
    names.update({f"{s}/tab.tga": (64, 16) for s in R.STYLES})
    for state in ("empty", "full"):
        names[f"slot_{state}.tga"] = (64, 32)
        names[f"pip_{state}.tga"] = (32, 32)
    names["preview_bar.tga"] = names["preview_pips.tga"] = (64, 64)
    return names


class RenderTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = pathlib.Path(cls.tmp.name)
        R.render_all(cls.out)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_files_sizes_mode(self):
        self.assertEqual(len(expected()), 51)
        for name, size in expected().items():
            with Image.open(self.out / name) as im:
                self.assertEqual(im.size, size, name)
                self.assertEqual(im.mode, "RGBA", name)

    def test_plain_mcp_black_and_white(self):
        im = Image.open(self.out / "plain/mcp.tga")
        r, g, b, a = im.getpixel((6, 6))
        self.assertTrue(max(r, g, b) < 20 and a > 250)
        self.assertTrue(any(min(p[:3]) > 235 and p[3] > 250 for p in im.getdata()))

    def test_border_centre_transparent(self):
        im = Image.open(self.out / "border.tga")
        self.assertEqual(im.getpixel((64, 64))[3], 0)
        self.assertGreater(max(p[3] for p in im.crop((0, 0, 128, 128)).getdata()), 200)

    def test_committed_media_matches(self):
        have = {str(p.relative_to(COMMITTED)).replace("\\", "/") for p in COMMITTED.rglob("*.tga")}
        self.assertEqual(have, set(expected()))
        for name, size in expected().items():
            with Image.open(COMMITTED / name) as im:
                self.assertEqual((im.size, im.mode), (size, "RGBA"), name)


if __name__ == "__main__":
    unittest.main()
