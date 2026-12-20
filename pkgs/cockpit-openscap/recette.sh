# Analyses de conformité OpenSCAP dans Cockpit (fork de DriverXavGeForce/cockpit-openscap,
# sans modification ; synchronisé avec l'origine avant l'ajout, décision d'Étienne du
# 2026-12-20). Debian seulement (précision d'Étienne du 2026-12-20).
# Le module appelle « oscap » et lit /usr/share/xml/scap/ssg/content/ssg-<os><version>-ds.xml.
DEPOT=technomagniaque/cockpit-openscap
BRANCHE=main
SECTION=admin
DEPENDS="cockpit-bridge, openscap-scanner"
RECOMMENDS="cockpit-ws, cockpit-system, ssg-debian, ssg-debderived"
BUILD_DEPS="make gettext"
DESCRIPTION="OpenSCAP security compliance scans for Cockpit
 Cockpit module that runs XCCDF compliance scans (CIS, STIG, PCI-DSS…)
 with the OpenSCAP scanner, shows the reports and generates remediation
 scripts (fork of DriverXavGeForce/cockpit-openscap)."

construire() {
    preparer_node 22
    NODE_ENV=production make
}

installer() {
    preparer_node 22
    NODE_ENV=production make install DESTDIR="${DEST}" PREFIX=/usr
    install -Dm644 README.md "${DEST}/usr/share/doc/cockpit-openscap/README.md"
}
