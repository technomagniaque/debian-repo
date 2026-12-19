# Client de bureau Deezer et TIDAL (fork de SONE), application Tauri.
# Tauri fait lui-même le .deb (dépendances : src-tauri/tauri.conf.json) ; la
# recette le reprend à la version du dépôt.
DEPOT=technomagniaque/dsone
BRANCHE=master
ARCH=amd64
BUILD_DEPS="pkg-config libssl-dev libwebkit2gtk-4.1-dev libgtk-3-dev libayatana-appindicator3-dev librsvg2-dev libsoup-3.0-dev libjavascriptcoregtk-4.1-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev libgstreamer-plugins-bad1.0-dev libsecret-1-dev libasound2-dev libpulse-dev libdbus-1-dev xdg-utils file"
DESCRIPTION="Unofficial Deezer and TIDAL desktop client"

version_amont() { valeur_json src-tauri/tauri.conf.json version; }

construire() {
    preparer_node 22
    preparer_rust
    local pnpm
    pnpm=$(node -p "require('./package.json').packageManager.split('@')[1]")
    npm exec --yes "pnpm@${pnpm}" -- install --frozen-lockfile
    npm exec --yes "pnpm@${pnpm}" -- tauri build --bundles deb
}

fabriquer() {
    local deb
    deb=$(ls src-tauri/target/release/bundle/deb/*.deb | head -1)
    reversionner "${deb}" "$1"
}
