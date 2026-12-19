# Partage de fichiers Samba/NFS/ksmbd pour Cockpit (fork 45Drives), branche feat/ksmbd.
# Étapes reprises de la construction réussie du 2026-12-01 (tâche cfs-deb-225500) ;
# dépendances : manifest.json, dependencies.ubuntu_common (pas de liste debian_trixie).
DEPOT=technomagniaque/cockpit-file-sharing
BRANCHE=feat/ksmbd
SOUS_MODULES=oui
SECTION=utils
DEPENDS="cockpit-bridge, coreutils, curl, attr, findutils, hostname, iproute2, libc-bin, systemd, nfs-kernel-server, samba-common-bin, python3-botocore"
RECOMMENDS="ksmbd-tools, rdma-core, ibverbs-utils, acl, nfs4-acl-tools"
DESCRIPTION="File sharing (Samba, NFS, ksmbd) for Cockpit
 Cockpit module to make file sharing with Samba, NFS and ksmbd easier
 (45Drives cockpit-file-sharing, technomagniaque branch feat/ksmbd)."

version_amont() { valeur_json manifest.json version; }

construire() {
    preparer_node 22
    export COREPACK_ENABLE_STRICT=0 YARN_NODE_LINKER=node-modules COREPACK_ENABLE_DOWNLOAD_PROMPT=0 CI=1
    corepack enable
    yarn install
    yarn workspace @45drives/houston-common-lib run build
    yarn workspace @45drives/houston-common-ui run build
    (cd file-sharing && yarn build-only)
}

installer() {
    install -d "${DEST}/usr/share/cockpit/file-sharing"
    cp -r file-sharing/dist/. "${DEST}/usr/share/cockpit/file-sharing/"
    install -Dm644 README.md "${DEST}/usr/share/doc/cockpit-file-sharing/README.md"
}
