# Placement NUMA des VM (dépôt numa-load-balencer). Debian seulement : codé pour
# Proxmox (seule exception au dépôt Arch, décision d'Étienne du 2026-12-19).
# packaging/build_deb.py produit 4 paquets : numa-place-common, pve-numa-place,
# xen-numa-place, kvm-numa-place (timers installés, non activés).
DEPOT=technomagniaque/numa-load-balencer
BRANCHE=main
DESCRIPTION="NUMA placement of virtual machines"

# version du dernier titre « ## X.Y.Z » de CHANGELOG.md (en avance sur les étiquettes)
version_amont() {
    version_max "$(version_etiquette 'numa-place-v*')" \
        "$(sed -n 's/^## \([0-9][0-9A-Za-z.]*\).*/\1/p' CHANGELOG.md | head -1)"
}

construire() {
    python3 -B -m py_compile numa_*.py
    python3 -m unittest discover -s tests
}

fabriquer() {
    python3 packaging/build_deb.py --version "${VERSION}" --out "$1"
}
