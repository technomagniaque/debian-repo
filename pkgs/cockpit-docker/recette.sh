# Module Cockpit de gestion des conteneurs Docker (fork technomagniaque).
DEPOT=technomagniaque/cockpit-docker
BRANCHE=main
SECTION=admin
DEPENDS="cockpit-bridge, docker.io | docker-ce"
RECOMMENDS="cockpit-ws, cockpit-system"
SUGGESTS=criu
BUILD_DEPS="make gettext"
DESCRIPTION="Cockpit module to manage Docker containers
 Cockpit page for Docker containers, images and volumes
 (technomagniaque fork)."

construire() {
    preparer_node 22
    npm ci --no-audit --no-fund
    touch node_modules/.npm-install.stamp
    NODE_ENV=production make
}

installer() {
    preparer_node 22
    NODE_ENV=production make install DESTDIR="${DEST}" PREFIX=/usr
}
