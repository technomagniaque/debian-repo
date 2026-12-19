# Module ZFS pour Cockpit (fork 45Drives), branche feat/permissions-avancees.
# Étapes reprises de la construction réussie du 2026-12-01 (file Docker du Z640,
# tâche zfs-deb-225500) ; dépendances : manifest.json, dependencies.debian_trixie.
DEPOT=technomagniaque/cockpit-zfs
BRANCHE=feat/permissions-avancees
SOUS_MODULES=oui
SECTION=utils
DEPENDS="cockpit-ws, cockpit-bridge, cockpit-system, cockpit-storaged, cockpit-packagekit, zfsutils-linux, python3, acl, attr, python3-pip, sqlite3, jq, msmtp, python3-dateutil"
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
    export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
    corepack enable
    local f
    for f in package.json houston-common/package.json houston-common/houston-common-*/package.json; do
        if [ -f "${f}" ]; then jq --tab 'del(.packageManager)' "${f}" | sponge "${f}"; fi
    done
    rm -rf .yarnrc.yml .yarn
    yarn set version stable
    yarn config set nodeLinker node-modules
    yarn config set enableScripts true
    yarn install
    make -C houston-common
    yarn --cwd zfs run build
}

installer() {
    install -d "${DEST}/usr/share/cockpit/zfs"
    cp -r zfs/dist/. "${DEST}/usr/share/cockpit/zfs/"
    cp -r system_files/. "${DEST}/"
    install -Dm644 README.md "${DEST}/usr/share/doc/cockpit-zfs/README.md"
}
