from pathlib import Path
import shutil
import tempfile
import unittest

from scripts.install_local import MARKER, ROOT, install, select_install


class LocalInstallTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.wow = self.root / "_forever_"
        self.wow.mkdir()

    def test_discovery_and_explicit_selection(self):
        missing = self.root / "missing" / "_forever_"
        with self.assertRaisesRegex(ValueError, "none.*--wow-dir"):
            select_install(None, [missing])
        self.assertEqual(self.wow, select_install(None, [missing, self.wow, self.wow]))

        second = self.root / "other" / "_forever_"
        second.mkdir(parents=True)
        with self.assertRaises(ValueError) as error:
            select_install(None, [self.wow, second])
        for detail in (str(self.wow), str(second), "--wow-dir"):
            self.assertIn(detail, str(error.exception))
        self.assertEqual(second, select_install(second, [self.wow, second]))
        for invalid in (missing, self.root):
            with self.assertRaisesRegex(ValueError, "--wow-dir"):
                select_install(invalid, [])

    def test_install_and_refresh_only_the_runtime(self):
        source = self.root / "checkout"
        shutil.copytree(ROOT / "src", source / "src")
        shutil.copy2(ROOT / "PartyAnimal.toc", source)
        (source / "README.md").touch()
        sibling = self.wow / "Interface/AddOns/OtherAddon/OtherAddon.toc"
        sibling.parent.mkdir(parents=True)
        sibling.write_bytes(b"other addon")

        target = install(source, self.wow)
        self.assertEqual(sibling.parent.parent / "PartyAnimal", target)
        paths = {file.relative_to(target).as_posix() for file in target.rglob("*") if file.is_file()}
        runtime = {file.relative_to(source).as_posix() for file in (source / "src").rglob("*") if file.is_file()}
        self.assertEqual(runtime | {"PartyAnimal.toc", MARKER}, paths)
        toc = (target / "PartyAnimal.toc").read_text().splitlines()
        entries = [line.replace("\\", "/") for line in toc if line and not line.startswith("#")]
        self.assertEqual(["src/Discovery.lua", "src/Roster.lua", "src/Game.lua"], entries)
        self.assertTrue(all((target / entry).is_file() for entry in entries))

        (source / "src/Game.lua").write_bytes(b"-- edited")
        install(source, self.wow)
        self.assertEqual(b"-- edited", (target / "src/Game.lua").read_bytes())
        # A failed copy must leave the last working install available for retry.
        (source / "PartyAnimal.toc").unlink()
        with self.assertRaises(OSError):
            install(source, self.wow)
        self.assertTrue((target / "PartyAnimal.toc").is_file())
        shutil.copy2(ROOT / "PartyAnimal.toc", source)
        install(source, self.wow)
        self.assertEqual(b"other addon", sibling.read_bytes())

    def test_unfamiliar_installation_is_untouched(self):
        target = self.wow / "Interface/AddOns/PartyAnimal"
        target.mkdir(parents=True)
        toc = target / "PartyAnimal.toc"
        toc.write_bytes(b"existing install")
        with self.assertRaisesRegex(ValueError, "Unfamiliar"):
            install(ROOT, self.wow)
        self.assertEqual([toc], list(target.iterdir()))
        self.assertEqual(b"existing install", toc.read_bytes())
