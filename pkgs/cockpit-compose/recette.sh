# Gestion de Docker Compose dans Cockpit (fork technomagniaque).
DEPOT=technomagniaque/cockpit-compose
BRANCHE=main
SECTION=admin
DEPENDS="cockpit-bridge"
RECOMMENDS="cockpit-ws, cockpit-system"
SUGGESTS="docker.io | docker-ce, docker-compose | docker-compose-plugin, podman-compose"
DESCRIPTION="Docker Compose management plugin for Cockpit
 Cockpit page to deploy and manage Docker Compose stacks, with Docker
 or Podman (technomagniaque fork)."

construire() {
    preparer_node 22
    npm ci --no-audit --no-fund
    npm run build
}

installer() {
    local dest="${DEST}/usr/share/cockpit/cockpit-compose"
    install -d "${dest}"
    install -m 0644 src/main.js src/main.css src/manifest.json src/index.html "${dest}/"
    cp -r src/assets "${dest}/"
    install -Dm644 THIRD-PARTY-NOTICES.txt "${DEST}/usr/share/doc/cockpit-compose/THIRD-PARTY-NOTICES.txt"
    install -Dm644 README.md "${DEST}/usr/share/doc/cockpit-compose/README.md"
}
