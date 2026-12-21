#!/usr/bin/env bash
#
# Construit le ou les .deb d'une recette : construire-paquet.sh <pkgs/nom> <commit> <sortie>
#
# Lancé par scripts/build-repo.sh, en root, dans un conteneur debian:trixie.
# Clone la branche de la recette au commit donné, calcule la version, appelle
# les fonctions de la recette et dépose les .deb finis dans <sortie>.
#
# Une recette (pkgs/<nom>/recette.sh, bash sourcé) définit :
#   DEPOT         propriétaire/nom du dépôt GitHub source           (obligatoire)
#   BRANCHE       branche suivie                                    (obligatoire)
#   DESCRIPTION   résumé, puis lignes longues commençant par une espace (obligatoire)
#   PAQUET        nom du paquet (défaut : nom du dossier)
#   ARCH          all ou amd64 (défaut all)
#   SECTION, DEPENDS, RECOMMENDS, SUGGESTS, CONFLICTS, PROVIDES, REPLACES, BREAKS
#   BUILD_DEPS    paquets Debian nécessaires à la construction
#   ETIQUETTES    expression régulière (grep -E) des étiquettes Git de version :
#                 si elle est définie, on construit la plus haute étiquette qui
#                 lui correspond (versions publiées) au lieu de la tête de BRANCHE
#   AMONT         propriétaire/nom du dépôt d'origine d'un fork : build-repo.sh
#                 avertit si le fork a du retard sur lui
#   SOUS_MODULES  oui pour initialiser les sous-modules Git
#   LICENCE       fichier de licence de la source (défaut LICENSE), copié en
#                 /usr/share/doc/<paquet>/copyright s'il existe
#   SCRIPTS_SOURCE dossier de la source qui contient les scripts du mainteneur
#                 (ex. packaging/debian-trixie) : repris à chaque construction,
#                 la ligne « #DEBHELPER# » retirée (pas de debhelper ici)
# et les fonctions :
#   preparer_source après le clone, avant les sous-modules (ex. corriger l'adresse
#                  d'un sous-module relatif qui n'existe pas dans le fork)
#   version_amont  version de base (défaut : dernière étiquette Git, sinon 0)
#   construire     compile, dans la source (facultatif)
#   installer      copie les fichiers dans $DEST                (paquet simple)
#   fabriquer      ou bien : dépose elle-même des .deb dans $1, à la version
#                  $VERSION (plusieurs paquets, ou .deb fait par un outil tiers)
# Scripts du mainteneur facultatifs : pkgs/<nom>/debian/{preinst,postinst,prerm,postrm},
# où @VERSION@ et @UPSTREAM@ sont remplacés ; ils passent avant ceux de SCRIPTS_SOURCE.
#
# Lancé avec REF=<étiquette> dans l'environnement quand la recette suit ETIQUETTES.
# Chaque .deb produit contient DEBIAN/md5sums (contrôle par « dpkg --verify »).
#
# Version : <base>.r<nombre de commits>.g<commit court>-1, sans « + » ni « ~ »
# (GitHub renomme ces caractères dans les noms des fichiers d'une Release).
#
set -euo pipefail

RECETTE_DIR=$(cd "$1" && pwd)
SHA=$2
SORTIE=$(cd "$3" && pwd)
NOM=$(basename "${RECETTE_DIR}")
SCRIPTS=$(cd "$(dirname "$0")" && pwd)
TRAVAIL=$(realpath -m "${TRAVAIL:-/tmp/build}")/${NOM}

# shellcheck source=commun.sh
source "${SCRIPTS}/commun.sh"

PAQUET=${NOM}
ARCH=all
SECTION=misc
DEPENDS= RECOMMENDS= SUGGESTS= CONFLICTS= PROVIDES= REPLACES= BREAKS=
BUILD_DEPS=
SOUS_MODULES=non
LICENCE=LICENSE
SCRIPTS_SOURCE=
MAINTAINER="technomagniaque <technomagniaque@users.noreply.github.com>"
DEPOT= BRANCHE= DESCRIPTION=
# shellcheck source=/dev/null
source "${RECETTE_DIR}/recette.sh"
: "${DEPOT:?DEPOT manquant}" "${BRANCHE:?BRANCHE manquante}" "${DESCRIPTION:?DESCRIPTION manquante}"

rm -rf "${TRAVAIL}"
mkdir -p "${TRAVAIL}/debs"
trap 'rm -rf "${TRAVAIL}"' EXIT

if [ -n "${BUILD_DEPS}" ]; then
    # shellcheck disable=SC2086
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ${BUILD_DEPS}
fi

SRC=${TRAVAIL}/src
DEST=${TRAVAIL}/racine
git clone --quiet --filter=blob:none --branch "${REF:-${BRANCHE}}" "https://github.com/${DEPOT}.git" "${SRC}"
cd "${SRC}"
git checkout --quiet --detach "${SHA}"
if declare -F preparer_source >/dev/null; then
    preparer_source
fi
if [ "${SOUS_MODULES}" = oui ]; then
    git submodule update --quiet --init --recursive
fi
SOURCE_DATE_EPOCH=$(git log -1 --format=%ct)

if declare -F version_amont >/dev/null; then base=$(version_amont); else base=$(version_etiquette); fi
base=$(printf '%s' "${base}" | tr -c 'A-Za-z0-9.\n' '.')
[[ ${base} =~ ^[0-9][A-Za-z0-9.]*$ ]] || { echo "version de base invalide : '${base}'" >&2; exit 1; }
UPSTREAM="${base}.r$(git rev-list --count HEAD).g${SHA:0:7}"
VERSION="${UPSTREAM}-1"
export SOURCE_DATE_EPOCH UPSTREAM VERSION SRC DEST RECETTE_DIR TRAVAIL MAINTAINER
echo "${NOM} : version ${VERSION}"

if declare -F construire >/dev/null; then
    (cd "${SRC}"; construire)
fi

if declare -F fabriquer >/dev/null; then
    (cd "${SRC}"; fabriquer "${TRAVAIL}/debs")
else
    declare -F installer >/dev/null || { echo "la recette n'a ni installer ni fabriquer" >&2; exit 1; }
    mkdir -p "${DEST}"
    (cd "${SRC}"; installer)

    if [ -f "${SRC}/${LICENCE}" ] && [ ! -e "${DEST}/usr/share/doc/${PAQUET}/copyright" ]; then
        install -Dm644 "${SRC}/${LICENCE}" "${DEST}/usr/share/doc/${PAQUET}/copyright"
    fi
    chmod -R u+rwX,go+rX,go-w "${DEST}"
    mkdir -p "${DEST}/DEBIAN"

    # fichiers de /etc : fichiers de configuration (gardés s'ils ont été modifiés)
    if [ -d "${DEST}/etc" ]; then
        (cd "${DEST}" && find etc -type f | sort | sed 's|^|/|') > "${DEST}/DEBIAN/conffiles"
        [ -s "${DEST}/DEBIAN/conffiles" ] || rm -f "${DEST}/DEBIAN/conffiles"
    fi

    for script in preinst postinst prerm postrm; do
        if [ -f "${RECETTE_DIR}/debian/${script}" ]; then
            sed -e "s/@VERSION@/${VERSION}/g" -e "s/@UPSTREAM@/${UPSTREAM}/g" \
                "${RECETTE_DIR}/debian/${script}" > "${DEST}/DEBIAN/${script}"
            chmod 0755 "${DEST}/DEBIAN/${script}"
        elif [ -n "${SCRIPTS_SOURCE}" ] && [ -f "${SRC}/${SCRIPTS_SOURCE}/${script}" ]; then
            grep -v '^#DEBHELPER#$' "${SRC}/${SCRIPTS_SOURCE}/${script}" > "${DEST}/DEBIAN/${script}"
            chmod 0755 "${DEST}/DEBIAN/${script}"
        fi
    done

    # dépendances des bibliothèques partagées des binaires ELF
    elfs=()
    while IFS= read -r -d '' f; do
        if readelf -h "${f}" >/dev/null 2>&1 && readelf -d "${f}" 2>/dev/null | grep -q NEEDED; then
            elfs+=("${f}")
        fi
    done < <(find "${DEST}" -path "${DEST}/DEBIAN" -prune -o -type f -print0)
    if [ "${#elfs[@]}" -gt 0 ]; then
        mkdir -p "${TRAVAIL}/shlibs/debian"
        touch "${TRAVAIL}/shlibs/debian/control"
        shlibs=$(cd "${TRAVAIL}/shlibs" && dpkg-shlibdeps -O "${elfs[@]}" | sed -n 's/^shlibs:Depends=//p')
        [ -n "${shlibs}" ] || { echo "dpkg-shlibdeps n'a trouvé aucune dépendance" >&2; exit 1; }
        DEPENDS=${DEPENDS:+${DEPENDS}, }${shlibs}
    fi

    {
        echo "Package: ${PAQUET}"
        echo "Version: ${VERSION}"
        echo "Architecture: ${ARCH}"
        echo "Maintainer: ${MAINTAINER}"
        echo "Installed-Size: $(du -sk --exclude=DEBIAN "${DEST}" | cut -f1)"
        for champ in Depends:DEPENDS Recommends:RECOMMENDS Suggests:SUGGESTS Conflicts:CONFLICTS \
                     Breaks:BREAKS Provides:PROVIDES Replaces:REPLACES; do
            variable=${champ#*:}
            valeur=${!variable}
            [ -z "${valeur}" ] || echo "${champ%%:*}: ${valeur}"
        done
        echo "Section: ${SECTION}"
        echo "Priority: optional"
        echo "Homepage: https://github.com/${DEPOT}"
        echo "Description: ${DESCRIPTION}"
    } > "${DEST}/DEBIAN/control"
    ecrire_md5sums "${DEST}"

    dpkg-deb -Zxz --root-owner-group --build "${DEST}" "${TRAVAIL}/debs/${PAQUET}_${VERSION}_${ARCH}.deb"
fi

# contrôle : au moins un .deb, tous lisibles et à la version du dépôt
shopt -s nullglob
debs=("${TRAVAIL}"/debs/*.deb)
[ "${#debs[@]}" -gt 0 ] || { echo "aucun .deb produit" >&2; exit 1; }
for deb in "${debs[@]}"; do
    completer_md5sums "${deb}"
    dpkg-deb --ctrl-tarfile "${deb}" | tar -t | grep -xE '(\./)?md5sums' >/dev/null \
        || { echo "$(basename "${deb}") : pas de md5sums" >&2; exit 1; }
    dpkg-deb --info "${deb}"
    v=$(dpkg-deb --field "${deb}" Version)
    [ "${v}" = "${VERSION}" ] || { echo "$(basename "${deb}") : version ${v}, attendu ${VERSION}" >&2; exit 1; }
    dpkg-deb --contents "${deb}" | awk '{ print $1, $6 }' | head -60
    mv "${deb}" "${SORTIE}/"
    echo "Produit : $(basename "${deb}")"
done
