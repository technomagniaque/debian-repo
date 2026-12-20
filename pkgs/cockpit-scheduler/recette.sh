# Planificateur de tâches pour Cockpit / Houston (fork 45Drives, sans modification ;
# synchronisé avec 45Drives/cockpit-scheduler avant chaque ajout, décision d'Étienne
# du 2026-12-20). Dépendances : manifest.json, dependencies.debian_common ; scripts
# d'installation repris de packaging/debian-trixie (sauvegarde et fusion de
# scheduler.conf, migration des tâches, service houston-scheduler-monitor).
DEPOT=technomagniaque/cockpit-scheduler
BRANCHE=main
SOUS_MODULES=oui
SECTION=utils
DEPENDS="cockpit-ws, cockpit-bridge, cockpit-system, cockpit-storaged, cockpit-packagekit, python3, python3-requests, rsync, findutils, smartmontools, mbuffer, pv, rclone (>= 1.59), netcat-openbsd"
BUILD_DEPS="make jq moreutils"
SCRIPTS_SOURCE=packaging/debian-trixie
DESCRIPTION="All-in-one task scheduling module for Cockpit (Houston UI)
 Cockpit module to schedule ZFS snapshots and replication, rsync,
 rclone cloud sync, scrubs, SMART tests and custom tasks with systemd
 timers (45Drives cockpit-scheduler)."

# Le sous-module est déclaré « ../houston-common.git » : depuis le fork, il
# pointerait vers technomagniaque/houston-common, qui n'existe pas.
preparer_source() {
    git submodule init
    git config submodule.houston-common.url https://github.com/45Drives/houston-common.git
}

version_amont() { valeur_json manifest.json version; }

construire() {
    preparer_node 22
    # Yarn déclaré par le projet (packageManager) et yarn.lock exact, comme cockpit-zfs
    export COREPACK_ENABLE_DOWNLOAD_PROMPT=0 YARN_NODE_LINKER=node-modules YARN_ENABLE_SCRIPTS=true
    corepack enable
    yarn --version
    local f
    for f in houston-common/package.json houston-common/houston-common-*/package.json; do
        if [ -f "${f}" ]; then jq --tab 'del(.packageManager)' "${f}" | sponge "${f}"; fi
    done
    yarn install --immutable
    make -C houston-common
    yarn --cwd scheduler run build
}

installer() {
    install -d "${DEST}/usr/share/cockpit/scheduler"
    cp -r scheduler/dist/. "${DEST}/usr/share/cockpit/scheduler/"
    # comme la cible system-files-install du Makefile : 0755 si exécutable, sinon 0644
    local rel mode
    while IFS= read -r rel; do
        mode=0644
        if [ -x "system_files/${rel}" ]; then mode=0755; fi
        install -D -m "${mode}" "system_files/${rel}" "${DEST}/${rel}"
    done < <(find system_files -type f ! -path '*/__pycache__/*' ! -path '*/.pytest_cache/*' -printf '%P\n')
    install -Dm644 README.md "${DEST}/usr/share/doc/cockpit-scheduler/README.md"
}
