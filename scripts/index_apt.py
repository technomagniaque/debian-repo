#!/usr/bin/env python3
"""Fusionne l'index APT publié (Packages) avec les strophes des nouveaux .deb.

    index_apt.py --ancien out/Packages --nouveau out/nouveaux.Packages \
                 --garder 3 --sortie out/Packages

- Une strophe = un paragraphe de Packages (séparé par une ligne vide).
- Le champ Filename est ramené au nom du fichier : le dépôt est « plat »,
  tous les .deb sont à la racine de la Release.
- Une nouvelle strophe remplace l'ancienne de même (Package, Version,
  Architecture) : un paquet recompilé (FORCE) garde son nom mais change de
  contenu, donc d'empreintes.
- Pour chaque (Package, Architecture), seules les GARDER versions les plus
  récentes restent (ordre de dpkg, par apt_pkg.version_compare).
- Affiche sur la sortie standard les fichiers .deb listés par l'index final,
  un par ligne (le script de publication supprime les autres).
"""
from __future__ import annotations

import argparse
import functools
import os
import sys
from typing import Dict, List, Tuple

import apt_pkg

Strophe = List[str]  # lignes brutes, continuations comprises


def lire(texte: str) -> List[Strophe]:
    """Découpe un fichier Packages en strophes (lignes brutes)."""
    strophes: List[Strophe] = []
    courante: Strophe = []
    for ligne in texte.splitlines():
        if ligne.strip() == "":
            if courante:
                strophes.append(courante)
                courante = []
            continue
        courante.append(ligne)
    if courante:
        strophes.append(courante)
    return strophes


def champ(strophe: Strophe, nom: str) -> str:
    """Valeur d'un champ simple (première ligne seulement)."""
    prefixe = nom.lower() + ":"
    for ligne in strophe:
        if not ligne[:1].isspace() and ligne.lower().startswith(prefixe):
            return ligne.split(":", 1)[1].strip()
    raise KeyError(nom)


def avec_nom_de_fichier(strophe: Strophe) -> Strophe:
    """Remplace Filename par son seul nom de fichier (dépôt plat)."""
    sortie = []
    for ligne in strophe:
        if not ligne[:1].isspace() and ligne.lower().startswith("filename:"):
            chemin = ligne.split(":", 1)[1].strip()
            ligne = "Filename: " + os.path.basename(chemin)
        sortie.append(ligne)
    return sortie


def cle(strophe: Strophe) -> Tuple[str, str, str]:
    return champ(strophe, "Package"), champ(strophe, "Version"), champ(strophe, "Architecture")


def fusionner(anciennes: List[Strophe], nouvelles: List[Strophe], garder: int) -> List[Strophe]:
    """Index final : nouvelles strophes prioritaires, GARDER versions par paquet."""
    if garder < 1:
        raise ValueError("garder doit valoir au moins 1")
    par_cle: Dict[Tuple[str, str, str], Strophe] = {}
    for strophe in anciennes:
        par_cle[cle(strophe)] = avec_nom_de_fichier(strophe)
    for strophe in nouvelles:
        par_cle[cle(strophe)] = avec_nom_de_fichier(strophe)

    groupes: Dict[Tuple[str, str], List[Strophe]] = {}
    for (paquet, _version, arch), strophe in par_cle.items():
        groupes.setdefault((paquet, arch), []).append(strophe)

    def comparer(a: Strophe, b: Strophe) -> int:
        return apt_pkg.version_compare(champ(a, "Version"), champ(b, "Version"))

    final: List[Strophe] = []
    for groupe in sorted(groupes):
        versions = sorted(groupes[groupe], key=functools.cmp_to_key(comparer), reverse=True)
        final.extend(versions[:garder])
    return final


def ecrire(strophes: List[Strophe]) -> str:
    return "".join("\n".join(s) + "\n\n" for s in strophes)


def main(argv: List[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--ancien", required=True, help="Packages publié (peut être absent ou vide)")
    ap.add_argument("--nouveau", required=True, help="strophes des nouveaux .deb (apt-ftparchive packages)")
    ap.add_argument("--garder", type=int, default=3, help="versions gardées par paquet (défaut 3)")
    ap.add_argument("--sortie", required=True, help="Packages à écrire")
    args = ap.parse_args(argv)

    apt_pkg.init_system()
    anciennes = lire(open(args.ancien, encoding="utf-8").read()) if os.path.exists(args.ancien) else []
    nouvelles = lire(open(args.nouveau, encoding="utf-8").read())
    final = fusionner(anciennes, nouvelles, args.garder)
    with open(args.sortie, "w", encoding="utf-8") as f:
        f.write(ecrire(final))
    for strophe in final:
        print(champ(strophe, "Filename"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
