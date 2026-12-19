"""Tests de scripts/index_apt.py (python3 -m unittest discover -s scripts/tests)."""
import io
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import apt_pkg  # noqa: E402

import index_apt  # noqa: E402

apt_pkg.init_system()


def strophe(paquet, version, arch="all", fichier=None, sha="0"):
    fichier = fichier or "./{}_{}_{}.deb".format(paquet, version, arch)
    return ("Package: {p}\nVersion: {v}\nArchitecture: {a}\nFilename: {f}\nSHA256: {s}\n"
            "Description: essai\n une ligne de suite\n").format(p=paquet, v=version, a=arch, f=fichier, s=sha)


class LectureTest(unittest.TestCase):
    def test_decoupe_et_continuations(self):
        texte = strophe("a", "1-1") + "\n\n\n" + strophe("b", "2-1")
        s = index_apt.lire(texte)
        self.assertEqual(len(s), 2)
        self.assertIn(" une ligne de suite", s[0])
        self.assertEqual(index_apt.champ(s[1], "package"), "b")

    def test_champ_absent(self):
        with self.assertRaises(KeyError):
            index_apt.champ(["Package: a"], "Version")

    def test_continuation_ne_compte_pas_comme_champ(self):
        s = ["Package: a", " Version: piege", "Version: 1-1"]
        self.assertEqual(index_apt.champ(s, "Version"), "1-1")


class FusionTest(unittest.TestCase):
    def fusion(self, anciennes, nouvelles, garder=3):
        return index_apt.fusionner(index_apt.lire(anciennes), index_apt.lire(nouvelles), garder)

    def test_nom_de_fichier_plat(self):
        final = self.fusion("", strophe("a", "1-1", fichier="./sous/a_1-1_all.deb"))
        self.assertEqual(index_apt.champ(final[0], "Filename"), "a_1-1_all.deb")

    def test_garde_les_trois_plus_recentes_ordre_dpkg(self):
        anciennes = "".join(strophe("a", v) + "\n" for v in ("1.0.r9.g1-1", "1.0.r10.g2-1", "1.0.r2.g3-1"))
        final = self.fusion(anciennes, strophe("a", "1.1.r11.g4-1"))
        versions = [index_apt.champ(s, "Version") for s in final]
        # r10 > r9 > r2 en ordre dpkg (et non lexical) ; r2 sort
        self.assertEqual(versions, ["1.1.r11.g4-1", "1.0.r10.g2-1", "1.0.r9.g1-1"])

    def test_nouvelle_remplace_meme_version(self):
        final = self.fusion(strophe("a", "1-1", sha="ancien"), strophe("a", "1-1", sha="neuf"))
        self.assertEqual(len(final), 1)
        self.assertEqual(index_apt.champ(final[0], "SHA256"), "neuf")

    def test_paquets_et_architectures_separes(self):
        anciennes = strophe("a", "1-1") + "\n" + strophe("b", "5-1", "amd64")
        final = self.fusion(anciennes, strophe("a", "1-1", "amd64"), garder=1)
        cles = sorted(index_apt.cle(s) for s in final)
        self.assertEqual(cles, [("a", "1-1", "all"), ("a", "1-1", "amd64"), ("b", "5-1", "amd64")])

    def test_garder_zero_refuse(self):
        with self.assertRaises(ValueError):
            self.fusion("", strophe("a", "1-1"), garder=0)


class MainTest(unittest.TestCase):
    def test_bout_en_bout_ancien_absent(self):
        with tempfile.TemporaryDirectory() as d:
            nouveau = os.path.join(d, "n")
            with open(nouveau, "w") as f:
                f.write(strophe("a", "2-1") + "\n" + strophe("a", "1-1"))
            sortie = os.path.join(d, "Packages")
            tampon = io.StringIO()
            with redirect_stdout(tampon):
                rc = index_apt.main(["--ancien", os.path.join(d, "absent"), "--nouveau", nouveau,
                                     "--garder", "1", "--sortie", sortie])
            self.assertEqual(rc, 0)
            self.assertEqual(tampon.getvalue().split(), ["a_2-1_all.deb"])
            texte = open(sortie).read()
            self.assertTrue(texte.endswith("\n\n"))
            self.assertNotIn("Version: 1-1", texte)


if __name__ == "__main__":
    unittest.main()
