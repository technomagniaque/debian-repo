# Capteurs pour Cockpit, branche feat/capteurs-supplementaires (puissance RAPL,
# fréquences, smartctl, français). En conflit avec cockpit-sensors : un seul à la fois.
DEPOT=technomagniaque/cockpit-sensors
BRANCHE=feat/capteurs-supplementaires
SECTION=admin
DEPENDS="cockpit-bridge, lm-sensors"
RECOMMENDS="cockpit-ws, cockpit-system"
SUGGESTS="pcp, cockpit-pcp, nvidia-smi, smartmontools"
PROVIDES=cockpit-sensors
CONFLICTS=cockpit-sensors
REPLACES=cockpit-sensors
BUILD_DEPS="make gettext"
DESCRIPTION="Cockpit sensors module with CPU power, frequencies and drives
 Cockpit page with lm-sensors readings, CPU power (RAPL), CPU
 frequencies, smartctl drive temperatures and a French translation
 (branch feat/capteurs-supplementaires)."

construire() {
    preparer_node 22
    NODE_ENV=production make
}

installer() {
    preparer_node 22
    NODE_ENV=production make install DESTDIR="${DEST}" PREFIX=/usr
}
