# rclone, depuis le fork technomagniaque/rclone (sans modification), aux versions
# publiées (étiquettes vX.Y.Z), compilé comme les binaires officiels
# (bin/cross-compile.go : sans cgo, -trimpath, -s, version au lien).
# Ajouté le 2026-12-20 (décision d'Étienne, question 6 = 3) : le rclone de
# Debian 13 (1.60.1, 2022) a 16 versions de retard. Remplace le paquet Debian
# « rclone » (même nom, version plus haute). Le fork se synchronise avec
# rclone/rclone ; build-repo.sh avertit s'il a du retard (AMONT).
DEPOT=technomagniaque/rclone
AMONT=rclone/rclone
BRANCHE=master
ETIQUETTES='^v[0-9]+\.[0-9]+\.[0-9]+$'
ARCH=amd64
SECTION=net
LICENCE=COPYING
SUGGESTS="ca-certificates, fuse3 | fuse"
DESCRIPTION="rsync for commandline cloud storage
 Rclone is a command line program to sync files and directories to and
 from many cloud storage providers (Google Drive, S3, WebDAV, SFTP...).
 Official upstream release built from the technomagniaque/rclone fork."

construire() {
    preparer_go "$(sed -n 's/^go \([0-9]*\.[0-9]*\).*/\1/p' go.mod)"
    local etiquette
    etiquette=$(git describe --tags --exact-match HEAD)
    CGO_ENABLED=0 go build -trimpath -ldflags "-s -X github.com/rclone/rclone/fs.Version=${etiquette}" -o rclone .
    # essais rapides : version, copie et contrôle entre deux dossiers locaux
    ./rclone version
    ./rclone version | head -1 | grep -qxF "rclone ${etiquette}"
    local essai
    essai=$(mktemp -d)
    mkdir -p "${essai}/a/b"
    printf 'un\n' > "${essai}/a/1.txt"
    printf 'deux\n' > "${essai}/a/b/2.txt"
    RCLONE_CONFIG=/notfound ./rclone copy "${essai}/a" "${essai}/c"
    RCLONE_CONFIG=/notfound ./rclone check "${essai}/a" "${essai}/c"
    rm -rf "${essai}"
    ./rclone completion bash - > rclone.bash
}

installer() {
    install -Dm755 rclone "${DEST}/usr/bin/rclone"
    install -d "${DEST}/usr/share/man/man1"
    gzip -9n < rclone.1 > "${DEST}/usr/share/man/man1/rclone.1.gz"
    chmod 0644 "${DEST}/usr/share/man/man1/rclone.1.gz"
    install -Dm644 rclone.bash "${DEST}/usr/share/bash-completion/completions/rclone"
    install -Dm644 README.md "${DEST}/usr/share/doc/rclone/README.md"
}
