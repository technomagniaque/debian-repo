# Extension Cockpit pour rclone (NAS ZFS, Google Drive). Le dépôt source a son
# propre constructeur de .deb (packaging/build_deb.py : control, postinst, prerm,
# postrm) : la recette s'en sert avec la version du dépôt.
DEPOT=technomagniaque/cockpit-rclone
BRANCHE=main
DESCRIPTION="Cockpit extension for rclone"

version_amont() {
    python3 -c 'import re; print(re.search(r"^VERSION = \"([^\"]+)\"", open("packaging/build_deb.py").read(), re.M).group(1))'
}

construire() {
    python3 -B -m py_compile backend/*.py
    python3 -m unittest discover -s tests
}

fabriquer() {
    python3 packaging/build_deb.py --out "$1" --version "${VERSION}"
}
