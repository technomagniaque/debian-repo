# Outil graphique de réglage des cartes RME HDSPe.
DEPOT=technomagniaque/hdspeconf
BRANCHE=main
ARCH=amd64
SECTION=sound
SUGGESTS=snd-hdspe-dkms
BUILD_DEPS="libwxgtk3.2-dev libasound2-dev"
DESCRIPTION="Configuration GUI for RME HDSPe sound cards
 User space configuration tool for RME HDSPe MADI, AES, RayDAT, AIO
 and AIO Pro cards driven by snd-hdspe."

# 1.0.2 : version installée à la main le 2026-12-01 (Z640), plus haute que la
# dernière étiquette (v1.0.1).
version_amont() { version_max "$(version_etiquette)" 1.0.2; }

construire() {
    # mêmes options qu'un paquet Debian (protection de pile, FORTIFY, RELRO, PIE)
    export DEB_BUILD_MAINT_OPTIONS=hardening=+all
    eval "$(dpkg-buildflags --export=sh)"
    export CXXFLAGS="${CXXFLAGS} -Wall"
    make depend
    make -j"$(nproc)"
    make test
}

installer() {
    install -Dm755 hdspeconf "${DEST}/usr/lib/hdspeconf/hdspeconf"
    strip "${DEST}/usr/lib/hdspeconf/hdspeconf"
    install -Dm644 dialog-warning.png "${DEST}/usr/lib/hdspeconf/dialog-warning.png"
    install -Dm755 /dev/stdin "${DEST}/usr/bin/hdspeconf" <<'SH'
#!/bin/sh
cd /usr/lib/hdspeconf && exec ./hdspeconf "$@"
SH
    install -Dm644 /dev/stdin "${DEST}/usr/share/applications/hdspeconf.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=HDSPeConf
Comment=Configuration GUI for RME HDSPe sound cards
Exec=hdspeconf
Terminal=false
Categories=AudioVideo;Audio;Mixer;
DESKTOP
}
