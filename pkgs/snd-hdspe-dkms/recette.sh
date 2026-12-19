# Pilote ALSA des cartes RME HDSPe, compilé sur la machine par DKMS.
DEPOT=technomagniaque/snd-hdspe
BRANCHE=main
SECTION=kernel
DEPENDS="dkms (>= 2.1.0.0)"
SUGGESTS=hdspeconf
PROVIDES=snd-hdspe
DESCRIPTION="ALSA driver for RME HDSPe sound cards (DKMS)
 Out-of-tree DKMS kernel module snd-hdspe for RME HDSPe RayDAT, AIO,
 AIO Pro, MADI and AES cards with live DMA hw_ptr, NO_PERIOD_WAKEUP
 dynamic IRQ gating, 32-sample period fix and threadirqs-safe locking."

# 1.0.6 : version installée à la main le 2026-12-01 (Z640), plus haute que la
# dernière étiquette (v1.0.5) : apt doit pouvoir la remplacer.
version_amont() { version_max "$(version_etiquette)" 1.0.6; }

installer() {
    local dest="${DEST}/usr/src/alsa-hdspe-${UPSTREAM}"
    install -d "${dest}"
    cp -a Makefile dkms.conf LICENSE README.md sound "${dest}/"
    if [ -d doc ]; then cp -a doc "${dest}/"; fi
    sed -i "s/^PACKAGE_VERSION=.*/PACKAGE_VERSION=\"${UPSTREAM}\"/" "${dest}/dkms.conf"
}
