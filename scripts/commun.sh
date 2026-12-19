# Fonctions offertes aux recettes (pkgs/<nom>/recette.sh). Sourcé par
# scripts/construire-paquet.sh, jamais lancé seul.

# Dernière étiquette Git atteignable, sans « v » initial ; « 0 » s'il n'y en a pas
# ou si elle ne commence pas par un chiffre. $1 : motif --match facultatif.
version_etiquette() {
    local motif=${1:-*} etiquette
    etiquette=$(git describe --tags --abbrev=0 --match "${motif}" --exclude='*-canary' 2>/dev/null) || etiquette=
    etiquette=${etiquette#"${motif%\*}"}
    etiquette=${etiquette#v}
    if [[ ${etiquette} =~ ^[0-9] ]]; then echo "${etiquette}"; else echo 0; fi
}

# La plus haute de deux versions, dans l'ordre de dpkg.
version_max() {
    if dpkg --compare-versions "$1" ge "$2"; then echo "$1"; else echo "$2"; fi
}

# Valeur d'une clé d'un fichier JSON (« a.b.c » pour une clé imbriquée).
valeur_json() {
    python3 -c 'import json,sys
v=json.load(open(sys.argv[1]))
for k in sys.argv[2].split("."):
    v=v[k]
print(v)' "$1" "$2"
}

# Node.js officiel (nodejs.org), majeure $1, dans /opt/node-$1, en tête du PATH.
# Debian 13 fournit Node 20 ; certains projets exigent plus récent (pnpm 11…).
preparer_node() {
    local majeure=$1 dossier=/opt/node-$1 base fichier
    if [ ! -x "${dossier}/bin/node" ]; then
        base="https://nodejs.org/dist/latest-v${majeure}.x"
        fichier=$(curl -fsSL "${base}/SHASUMS256.txt" | awk '/linux-x64\.tar\.xz$/ { print $2; exit }')
        [ -n "${fichier}" ] || { echo "Node ${majeure} introuvable sur nodejs.org" >&2; return 1; }
        curl -fsSL -o "/tmp/${fichier}" "${base}/${fichier}"
        (cd /tmp && curl -fsSL "${base}/SHASUMS256.txt" | grep " ${fichier}\$" | sha256sum -c -)
        mkdir -p "${dossier}"
        tar -xJf "/tmp/${fichier}" -C "${dossier}" --strip-components=1
        rm -f "/tmp/${fichier}"
    fi
    export PATH="${dossier}/bin:${PATH}"
    echo "Node $(node --version), npm $(npm --version)"
}

# Rust stable par rustup (paquet Debian « rustup »), pour l'utilisateur root.
preparer_rust() {
    command -v rustup >/dev/null || apt-get install -y --no-install-recommends rustup
    rustup toolchain install stable --profile minimal
    rustup default stable
    export PATH="${HOME}/.cargo/bin:${PATH}"
    echo "$(rustc --version)"
}

# Reconstruit un .deb produit par un outil tiers (Tauri, electron-builder…)
# avec la version du dépôt : reversionner <deb> <dossier de sortie>.
# Le nom du paquet et ses dépendances restent ceux de l'outil.
reversionner() {
    local deb=$1 sortie=$2 racine paquet arch
    racine=$(mktemp -d)
    dpkg-deb -R "${deb}" "${racine}"
    sed -i "s/^Version: .*/Version: ${VERSION}/" "${racine}/DEBIAN/control"
    sed -i "s/^Maintainer: .*/Maintainer: ${MAINTAINER}/" "${racine}/DEBIAN/control"
    paquet=$(sed -n 's/^Package: //p' "${racine}/DEBIAN/control")
    arch=$(sed -n 's/^Architecture: //p' "${racine}/DEBIAN/control")
    dpkg-deb -Zxz --root-owner-group --build "${racine}" "${sortie}/${paquet}_${VERSION}_${arch}.deb"
    rm -rf "${racine}"
}
