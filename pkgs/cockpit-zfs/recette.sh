# Module ZFS pour Cockpit (fork 45Drives), branche feat/permissions-avancees.
# Étapes reprises du Makefile de 45Drives et de la construction du 2026-12-01 (Z640,
# tâche zfs-deb-225500) ; dépendances : manifest.json, dependencies.debian_trixie.
DEPOT=technomagniaque/cockpit-zfs
BRANCHE=feat/permissions-avancees
SOUS_MODULES=oui
SECTION=utils
DEPENDS="cockpit-ws, cockpit-bridge, cockpit-system, cockpit-storaged, cockpit-packagekit, zfsutils-linux, python3, acl, attr, python3-pip, sqlite3, jq, msmtp, python3-dateutil, mbuffer"
RECOMMENDS="cockpit-alerts, nfs4-acl-tools, nfs-kernel-server, nfs-common"
SUGGESTS=python3-libzfs
BUILD_DEPS="make jq moreutils"
DESCRIPTION="ZFS manager for Cockpit
 Cockpit module to manage ZFS pools, datasets, snapshots and
 permissions (45Drives cockpit-zfs, technomagniaque branch
 feat/permissions-avancees)."

version_amont() { valeur_json manifest.json version; }

construire() {
    preparer_node 22
    # Yarn déclaré par le projet (packageManager, yarn@4.17.0) par corepack, et
    # installation immuable : yarn.lock doit correspondre exactement. bootstrap.sh
    # de 45Drives installe au contraire la dernière Yarn (« set version stable »),
    # qui réécrit yarn.lock : refusé sur GitHub Actions (CI=true), et non
    # reproductible.
    export COREPACK_ENABLE_DOWNLOAD_PROMPT=0 YARN_NODE_LINKER=node-modules YARN_ENABLE_SCRIPTS=true
    corepack enable
    yarn --version
    # comme la cible houston-common du Makefile : le sous-module ne déclare pas
    # son propre gestionnaire
    local f
    for f in houston-common/package.json houston-common/houston-common-*/package.json; do
        if [ -f "${f}" ]; then jq --tab 'del(.packageManager)' "${f}" | sponge "${f}"; fi
    done
    yarn install --immutable
    make -C houston-common
    yarn --cwd zfs run build
}

installer() {
    install -d "${DEST}/usr/share/cockpit/zfs"
    cp -r zfs/dist/. "${DEST}/usr/share/cockpit/zfs/"
    cp -r system_files/. "${DEST}/"
    install -Dm644 README.md "${DEST}/usr/share/doc/cockpit-zfs/README.md"
}
