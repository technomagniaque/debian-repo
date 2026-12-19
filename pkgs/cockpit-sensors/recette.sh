# Capteurs lm-sensors et leur historique PCP dans Cockpit (branche main).
DEPOT=technomagniaque/cockpit-sensors
BRANCHE=main
SECTION=admin
DEPENDS="cockpit-bridge, lm-sensors"
RECOMMENDS="cockpit-ws, cockpit-system"
SUGGESTS="pcp, cockpit-pcp, nvidia-smi"
CONFLICTS=cockpit-sensors-git
BUILD_DEPS="make gettext"
DESCRIPTION="Cockpit module showing lm-sensors readings
 Cockpit page with the readings of lm-sensors and their PCP history
 (technomagniaque fork, branch main)."

construire() {
    preparer_node 22
    NODE_ENV=production make
}

installer() {
    preparer_node 22
    NODE_ENV=production make install DESTDIR="${DEST}" PREFIX=/usr
}
