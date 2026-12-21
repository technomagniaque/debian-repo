# debian-repo

Dépôt APT de **technomagniaque** pour **Debian 13 (trixie)** et Proxmox VE 9.
L'action [Build](.github/workflows/build.yml) construit les paquets de `pkgs/`
depuis les dépôts GitHub de technomagniaque, signe l'index avec une clé GPG
dédiée et publie le tout dans la Release [`repo`](../../releases/tag/repo).

Elle tourne chaque jour à 18 h (heure de Toronto), à chaque changement de
`pkgs/` ou `scripts/`, et à la demande (Actions → Build → Run workflow). Elle ne
reconstruit que les paquets dont la branche source ou la recette a changé.
Les 3 versions les plus récentes de chaque paquet restent disponibles.

Le dépôt jumeau pour Arch Linux et CachyOS est
[archlinux-repo](https://github.com/technomagniaque/archlinux-repo).

## Paquets

| Paquet | Source | Branche |
|---|---|---|
| cockpit-docker | technomagniaque/cockpit-docker | main |
| cockpit-dockermanager | technomagniaque/cockpit-dockermanager | main |
| cockpit-compose | technomagniaque/cockpit-compose | main |
| cockpit-sensors | technomagniaque/cockpit-sensors | main |
| cockpit-sensors-git | technomagniaque/cockpit-sensors | feat/capteurs-supplementaires |
| cockpit-rclone | technomagniaque/cockpit-rclone | main |
| cockpit-zfs | technomagniaque/cockpit-zfs | feat/permissions-avancees |
| cockpit-file-sharing | technomagniaque/cockpit-file-sharing | feat/ksmbd |
| cockpit-scheduler | technomagniaque/cockpit-scheduler (fork de 45Drives) | main |
| cockpit-openscap | technomagniaque/cockpit-openscap (fork de DriverXavGeForce) | main |
| snd-hdspe-dkms | technomagniaque/snd-hdspe | main |
| hdspeconf | technomagniaque/hdspeconf | main |
| dsone | technomagniaque/dsone | master |
| mygdoc | technomagniaque/mygdoc | main |
| numa-place-common, pve-numa-place, kvm-numa-place, xen-numa-place | technomagniaque/numa-load-balencer | main |
| rclone | technomagniaque/rclone (fork de rclone/rclone) | dernière étiquette `vX.Y.Z` |

`cockpit-sensors` et `cockpit-sensors-git` sont en conflit : un seul à la fois.
`numa-place` (fait pour Proxmox), `cockpit-openscap` et `rclone` (Arch fournit déjà la version officielle à jour) n'existent que pour Debian.
Les forks sans modification sont synchronisés avec leur dépôt d'origine avant
d'être ajoutés.
`rclone` suit les versions publiées (étiquettes) et non la branche de
développement ; il remplace le `rclone` de Debian 13 (1.60.1), compilé comme
les binaires officiels (sans cgo). La construction avertit quand le fork a du
retard sur rclone/rclone (variable `AMONT` de la recette).

## Utilisation

1. Télécharger la clé de signature et vérifier son empreinte,
   `0E77 66BC 222D DCC5 F256  FBF1 BC7E 9B2E F278 91DC` :

   ```sh
   sudo install -d -m 0755 /etc/apt/keyrings
   sudo curl -fsSL -o /etc/apt/keyrings/technomagniaque-debian.asc \
       https://github.com/technomagniaque/debian-repo/releases/download/repo/technomagniaque-debian.asc
   gpg --show-keys --with-fingerprint /etc/apt/keyrings/technomagniaque-debian.asc
   ```

2. Déclarer le dépôt dans `/etc/apt/sources.list.d/technomagniaque.sources` :

   ```
   Types: deb
   URIs: https://github.com/technomagniaque/debian-repo/releases/download/repo/
   Suites: ./
   Signed-By: /etc/apt/keyrings/technomagniaque-debian.asc
   ```

3. `sudo apt update` puis, par exemple, `sudo apt install cockpit-sensors-git`.

## Versions

`<version de base>.r<nombre de commits>.g<commit>-1`, par exemple
`1.0.6.r157.gbfcbe7d-1`. La base vient de la source (manifeste, étiquette ou
journal des changements, selon la recette). Pas de `+` ni de `~` : GitHub
renomme ces caractères dans les fichiers d'une Release.

Chaque `.deb` contient `DEBIAN/md5sums` (ajouté aussi aux paquets faits par un
outil tiers) : `dpkg --verify <paquet>` contrôle les fichiers installés.

## Ajouter un paquet

Créer `pkgs/<nom>/recette.sh` (variables `DEPOT`, `BRANCHE`, `DESCRIPTION`…,
fonctions `construire` et `installer` ou `fabriquer`), et au besoin
`pkgs/<nom>/debian/{postinst,prerm,…}`. Le mode d'emploi complet est en tête
de [`scripts/construire-paquet.sh`](scripts/construire-paquet.sh), les
fonctions offertes aux recettes dans [`scripts/commun.sh`](scripts/commun.sh).
Tout nouveau logiciel de technomagniaque entre ici **et** dans archlinux-repo.

Essai d'un seul paquet : Actions → Build → Run workflow, champ « only ».
