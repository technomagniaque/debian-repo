# Client Google Docs de bureau (Electron). Debian n'a pas de paquet electron :
# electron-builder fait un .deb qui embarque Electron ; la recette le reprend à
# la version du dépôt. (Le paquet Arch, lui, utilise l'electron du système.)
DEPOT=technomagniaque/mygdoc
BRANCHE=main
ARCH=amd64
DESCRIPTION="Desktop client for Google Docs"

version_amont() { valeur_json package.json version; }

construire() {
    preparer_node 22
    npm ci --no-audit --no-fund
    npm run build
    test -f dist/main/main.js
    npx --no-install electron-builder --linux deb --publish never
}

fabriquer() {
    local deb
    deb=$(ls release/*.deb | head -1)
    reversionner "${deb}" "$1"
}
