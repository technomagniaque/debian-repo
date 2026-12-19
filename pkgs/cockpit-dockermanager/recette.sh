# Gestionnaire Docker léger pour Cockpit (fork technomagniaque).
DEPOT=technomagniaque/cockpit-dockermanager
BRANCHE=main
SECTION=admin
DEPENDS="cockpit-bridge, docker.io | docker-ce"
RECOMMENDS="cockpit-ws, cockpit-system"
DESCRIPTION="Lightweight Docker container manager for Cockpit
 Cockpit page to list, start, stop and inspect Docker containers
 (technomagniaque fork)."

version_amont() { valeur_json dockermanager/manifest.json version; }

installer() {
    install -d "${DEST}/usr/share/cockpit/dockermanager"
    install -m 0644 dockermanager/* "${DEST}/usr/share/cockpit/dockermanager/"
}
