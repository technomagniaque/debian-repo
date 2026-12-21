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

# Go officiel (go.dev), dernière version stable de la série $1 (ex. 1.26), dans
# /opt/go-$1, en tête du PATH ; somme SHA-256 de go.dev vérifiée. Debian 13
# fournit Go 1.24 ; certains projets exigent plus récent (rclone 1.76 : Go 1.26).
# GOTOOLCHAIN=local : Go ne télécharge jamais une autre chaîne de lui-même.
preparer_go() {
    local serie=$1 dossier=/opt/go-$1 fichier sha
    if [ ! -x "${dossier}/bin/go" ]; then
        read -r fichier sha < <(curl -fsSL 'https://go.dev/dl/?mode=json&include=all' | python3 -c '
import json, sys
serie = sys.argv[1]
for r in json.load(sys.stdin):          # du plus récent au plus ancien
    v = r["version"]
    if r["stable"] and (v == "go" + serie or v.startswith("go" + serie + ".")):
        for f in r["files"]:
            if f["os"] == "linux" and f["arch"] == "amd64" and f["kind"] == "archive":
                print(f["filename"], f["sha256"])
                sys.exit(0)
sys.exit(1)' "${serie}") || { echo "Go ${serie} introuvable sur go.dev" >&2; return 1; }
        curl -fsSL -o "/tmp/${fichier}" "https://go.dev/dl/${fichier}"
        echo "${sha}  /tmp/${fichier}" | sha256sum -c -
        mkdir -p "${dossier}"
        tar -xzf "/tmp/${fichier}" -C "${dossier}" --strip-components=1
        rm -f "/tmp/${fichier}"
    fi
    export PATH="${dossier}/bin:${PATH}" GOTOOLCHAIN=local
    go version
}

# DEBIAN/md5sums d'une arborescence de paquet $1 (comme dh_md5sums : tous les
# fichiers ordinaires hors DEBIAN, sauf les conffiles, que dpkg contrôle déjà
# par leur propre somme). Permet « dpkg --verify ».
ecrire_md5sums() {
    local racine=$1
    (
        cd "${racine}"
        find . -path ./DEBIAN -prune -o -type f -print | sed 's|^\./||' | LC_ALL=C sort |
            if [ -f DEBIAN/conffiles ]; then grep -vxF -f <(sed 's|^/||' DEBIAN/conffiles); else cat; fi |
            tr '\n' '\0' | xargs -0 -r md5sum > DEBIAN/md5sums
    )
    [ -s "${racine}/DEBIAN/md5sums" ] || rm -f "${racine}/DEBIAN/md5sums"
}

# Ajoute DEBIAN/md5sums à un .deb $1 qui n'en a pas (paquet fait par un outil
# tiers ou par « fabriquer ») ; le reconstruit sur place.
completer_md5sums() {
    local deb=$1 racine
    if dpkg-deb --ctrl-tarfile "${deb}" | tar -t | grep -xE '(\./)?md5sums' >/dev/null; then
        return 0
    fi
    racine=$(mktemp -d)
    dpkg-deb -R "${deb}" "${racine}"
    ecrire_md5sums "${racine}"
    dpkg-deb -Zxz --root-owner-group --build "${racine}" "${deb}" >/dev/null
    rm -rf "${racine}"
    echo "md5sums ajouté : $(basename "${deb}")"
}
