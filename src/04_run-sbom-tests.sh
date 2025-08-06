#!/bin/bash
# ==============================================================================
# Skript: 05_run_sbom_tests.sh
# Zweck:  Testet die Kompatibilität der Container-Technologien mit modernen
#         SBOM-Werkzeugen (Software Bill of Materials).
# Hinweis: Dieses Skript ist Teil der Container-Testumgebung für die Masterarbeit "Nutzwertanalyse von Container-Alternativen".
#          Es sollte im Verzeichnis 'container-tests/src' ausgeführt werden.
#          Die Ergebnisse werden im Verzeichnis 'container-tests/results' gespeichert.
# ==============================================================================
# Version: 1.0
# Autor:  Christoph Remus, Matrikel-Nummer 70365030
# Datum:  04.08.2025
# ==============================================================================

set -e
RESULTS_DIR="$(dirname "$0")/../results"
mkdir -p "$RESULTS_DIR"

# Konfiguration
IMAGE_WORKLOAD="perf-test-workload"
PODMAN_IMAGE="localhost/perf-test-workload"
CTR_IMAGE="docker.io/library/perf-test-workload:latest"
SBOM_FORMAT="spdx-json" # Ein gängiges, standardisiertes Format

echo "Beginne mit der Erstellung der Software Bill of Materials (SBOM)..."
echo "-----------------------------------------------------"

# --- 1. Docker ---
echo "SBOM für Docker-Image..."
syft docker:${IMAGE_WORKLOAD}:latest -o ${SBOM_FORMAT} > "${RESULTS_DIR}/docker-sbom.json"
echo "Docker-SBOM erfolgreich erstellt."
echo "-----------------------------------------------------"


# --- 2. Podman ---
echo "SBOM für Podman-Image..."
sudo syft podman:${PODMAN_IMAGE}:latest -o ${SBOM_FORMAT} > "${RESULTS_DIR}/podman-sbom.json"
echo "Podman-SBOM erfolgreich erstellt."
echo "-----------------------------------------------------"


# --- 3. containerd / Kata ---
echo "SBOM für containerd-Image (via Export)..."
# Schritt 3a: Image exportieren
IMAGE_TAR_PATH="${RESULTS_DIR}/containerd-image.tar"
sudo ctr -n k8s.io image export "$IMAGE_TAR_PATH" "$CTR_IMAGE"
# Schritt 3b: Die exportierte Datei scannen
syft file:"$IMAGE_TAR_PATH" -o ${SBOM_FORMAT} > "${RESULTS_DIR}/containerd-sbom.json"
# Schritt 3c: Temporäre Datei löschen
rm "$IMAGE_TAR_PATH"
echo "containerd-SBOM erfolgreich erstellt."
echo "-----------------------------------------------------"


# --- 4. LXC ---
echo "SBOM für LXC-Systemcontainer (Paket-Inventarisierung)..."
# Schritt 4a: Container starten
sudo lxc-start -n lxc-master-template
sleep 5 # Kurz warten bis der Container bereit ist
# Schritt 4b: SBOM-äquivalente Paketliste im Container erstellen
# Wir nutzen hier Syft direkt im Container, um ein vergleichbares Format zu erhalten.
# Dazu müssen wir syft erst in den Container kopieren.
sudo cp /usr/local/bin/syft /var/lib/lxc/lxc-master-template/rootfs/tmp/
sudo lxc-attach -n lxc-master-template -- /tmp/syft packages dir:/ -o ${SBOM_FORMAT} > "${RESULTS_DIR}/lxc-sbom.json"
# Schritt 4c: Container stoppen
sudo lxc-stop -n lxc-master-template
echo "LXC-SBOM erfolgreich erstellt."
echo "-----------------------------------------------------"

# --- Berechtigungen anpassen ---
if [ -n "$SUDO_USER" ]; then
    sudo chown -R "$SUDO_USER":"$SUDO_USER" "$RESULTS_DIR"
fi

echo -e "\nAlle SBOMs erfolgreich erstellt und im Verzeichnis '${RESULTS_DIR}' gespeichert."