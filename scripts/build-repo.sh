#!/usr/bin/env bash
#
# Construit les paquets de pkgs/ dont la branche source ou la recette a changé
# depuis leur dernière construction, et met à jour le dépôt APT « plat » publié
# dans la Release GitHub « repo » de ce dépôt.
#
# Tourne en root dans un conteneur debian:trixie (voir .github/workflows/build.yml).
# Environnement :
#   GH_TOKEN          jeton autorisé à écrire les Releases de ce dépôt
#   GITHUB_REPOSITORY propriétaire/nom de ce dépôt
#   SIGNING_KEY       clé GPG privée (armure) qui signe l'index (InRelease, Release.gpg)
#   FORCE=true        tout reconstruire, modifié ou non
#   ONLY="a b"        seulement ces paquets (noms des dossiers de pkgs/)
#
set -euo pipefail

NOM_CLE=technomagniaque-debian
EMPREINTE=0E7766BC222DDCC5F256FBF1BC7E9B2EF27891DC   # clé dédiée du dépôt (Ed25519)
TAG=repo
GARDER=3                                             # versions gardées par paquet
ROOT=$(pwd)
OUT="${ROOT}/out"            # index et état téléchargés, index reconstruit
NEUFS="${OUT}/neufs"         # .deb construits pendant ce passage
INDEX="${OUT}/index"         # fichiers d'index à publier
export TRAVAIL=/tmp/build
FORCE=${FORCE:-false}
ONLY=${ONLY:-}
GH=(gh --repo "${GITHUB_REPOSITORY}")

rm -rf "${NEUFS}" "${INDEX}"
mkdir -p "${OUT}" "${NEUFS}" "${INDEX}" "${TRAVAIL}"

# --- clé de signature, dans un trousseau temporaire
GNUPGHOME=$(mktemp -d)
export GNUPGHOME
printf '%s\n' "${SIGNING_KEY}" | gpg --batch --quiet --import
KEYID=$(gpg --batch --with-colons --list-secret-keys | awk -F: '/^fpr/ { print $10; exit }')
if [ "${KEYID}" != "${EMPREINTE}" ]; then
    echo "::error::clé de signature inattendue (${KEYID:-aucune}), attendu ${EMPREINTE}"
    exit 1
fi
gpg --batch --armor --export "${KEYID}" > "${OUT}/${NOM_CLE}.asc"

# --- dépôt publié : index et état des constructions (rien au premier passage)
if ! "${GH[@]}" release view "${TAG}" >/dev/null 2>&1; then
    "${GH[@]}" release create "${TAG}" --latest=false --title "Dépôt APT technomagniaque" \
        --notes "Dépôt APT (Debian 13) de technomagniaque, mis à jour par l'action Build. Voir le README."
fi
rm -f "${OUT}/Packages" "${OUT}/state.txt"
"${GH[@]}" release download "${TAG}" --dir "${OUT}" --clobber \
    --pattern Packages --pattern state.txt || true
touch "${OUT}/state.txt"

# --- construire ce qui a changé
built=()
failed=()
for dir in "${ROOT}"/pkgs/*/; do
    name=$(basename "${dir}")
    if [ -n "${ONLY}" ] && [[ " ${ONLY} " != *" ${name} "* ]]; then
        continue
    fi

    read -r depot branche < <(bash -c 'source "$1/recette.sh"; echo "${DEPOT} ${BRANCHE}"' _ "${dir}")
    sha=$(git ls-remote "https://github.com/${depot}.git" "refs/heads/${branche}" | cut -f1)
    if [ -z "${sha}" ]; then
        echo "::error::${name} : branche ${branche} introuvable dans ${depot}"
        failed+=("${name}")
        continue
    fi
    recipe=$(cd "${dir}" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16)
    previous=$(awk -v n="${name}" '$1 == n { print $2 " " $3 }' "${OUT}/state.txt")
    if [ "${FORCE}" != true ] && [ "${previous}" = "${sha} ${recipe}" ]; then
        echo "${name} : inchangé (${sha:0:7})"
        continue
    fi

    echo "::group::${name} (${branche} ${sha:0:7})"
    if bash "${ROOT}/scripts/construire-paquet.sh" "${dir}" "${sha}" "${NEUFS}"; then
        awk -v n="${name}" '$1 != n' "${OUT}/state.txt" > "${OUT}/state.new"
        echo "${name} ${sha} ${recipe}" >> "${OUT}/state.new"
        mv "${OUT}/state.new" "${OUT}/state.txt"
        built+=("${name}")
        echo "::endgroup::"
    else
        echo "::endgroup::"
        echo "::error::${name} : échec de la construction"
        failed+=("${name}")
    fi
done

# --- publier
shopt -s nullglob
neufs=("${NEUFS}"/*.deb)
if [ "${#neufs[@]}" -gt 0 ]; then
    (cd "${NEUFS}" && apt-ftparchive packages .) > "${OUT}/neufs.Packages"
    python3 "${ROOT}/scripts/index_apt.py" --ancien "${OUT}/Packages" --nouveau "${OUT}/neufs.Packages" \
        --garder "${GARDER}" --sortie "${INDEX}/Packages" > "${OUT}/listes.txt"
    gzip -9nk "${INDEX}/Packages"
    xz -k "${INDEX}/Packages"
    apt-ftparchive \
        -o APT::FTPArchive::Release::Origin=technomagniaque \
        -o APT::FTPArchive::Release::Label=technomagniaque \
        -o APT::FTPArchive::Release::Architectures="amd64 all" \
        -o APT::FTPArchive::Release::Description="Paquets de technomagniaque pour Debian 13" \
        release "${INDEX}" > "${OUT}/Release"
    mv "${OUT}/Release" "${INDEX}/Release"
    gpg --batch --yes --local-user "${KEYID}" --clearsign -o "${INDEX}/InRelease" "${INDEX}/Release"
    gpg --batch --yes --local-user "${KEYID}" --armor --detach-sign -o "${INDEX}/Release.gpg" "${INDEX}/Release"
    gpg --batch --verify "${INDEX}/InRelease"
    gpg --batch --verify "${INDEX}/Release.gpg" "${INDEX}/Release"

    # les paquets d'abord, puis l'index qui les liste
    for deb in "${neufs[@]}"; do
        if grep -qxF "$(basename "${deb}")" "${OUT}/listes.txt"; then
            "${GH[@]}" release upload "${TAG}" --clobber "${deb}"
        fi
    done
    "${GH[@]}" release upload "${TAG}" --clobber \
        "${INDEX}/Packages" "${INDEX}/Packages.gz" "${INDEX}/Packages.xz" \
        "${INDEX}/Release" "${INDEX}/InRelease" "${INDEX}/Release.gpg"

    # retirer les .deb que l'index ne liste plus (versions au-delà des ${GARDER} plus récentes)
    "${GH[@]}" release view "${TAG}" --json assets --jq '.assets[].name' | while read -r asset; do
        case "${asset}" in
            *.deb)
                if ! grep -qxF "${asset}" "${OUT}/listes.txt"; then
                    echo "retrait de ${asset}"
                    "${GH[@]}" release delete-asset "${TAG}" "${asset}" --yes
                fi
                ;;
        esac
    done
fi
"${GH[@]}" release upload "${TAG}" --clobber "${OUT}/state.txt" "${OUT}/${NOM_CLE}.asc"

echo "Construits : ${built[*]:-aucun}"
if [ "${#failed[@]}" -gt 0 ]; then
    echo "::error::Échecs : ${failed[*]}"
    exit 1
fi
