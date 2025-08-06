#!/bin/bash
# ==============================================================================
# Skript: 00_build-and-prepare.sh 
# Zweck:  Baut alle notwendigen Container-Images, importiert sie für die
#         verschiedenen Runtimes und richtet das LXC-Template ein.
# Autor:  Christoph Remus, Matrikel-Nummer 70365030
# Datum:  04.08.2025
# Version: 1.0
# Hinweis: Dieses Skript ist Teil der Container-Testumgebung für die
#          Masterarbeit "Nutzwertanalyse von Container-Alternativen ".
#          Es sollte im Verzeichnis 'container-tests/src' ausgeführt werden.
# ==============================================================================

# Bricht bei jedem Fehler sofort ab, um eine teil-konfigurierte
# Umgebung zu verhindern.
set -e

# Definiere den Pfad zu den Dockerfiles relativ zum Skript-Verzeichnis
DOCKERFILE_DIR="../images"

echo "Schritt 1: Baue Docker-Images aus '${DOCKERFILE_DIR}'..."
docker build -t perf-test-idle -f "${DOCKERFILE_DIR}/Dockerfile.idle" ..
docker build -t perf-test-workload -f "${DOCKERFILE_DIR}/Dockerfile.workload" ..
echo "Docker-Images erfolgreich gebaut."
echo "-----------------------------------------------------"


echo "Schritt 2: Bereite Images für Podman (root) vor..."
# Baut die Images nativ für Podman, um Import-Probleme zu umgehen.
sudo podman build -t localhost/perf-test-idle -f "${DOCKERFILE_DIR}/Dockerfile.idle" ..
sudo podman build -t localhost/perf-test-workload -f "${DOCKERFILE_DIR}/Dockerfile.workload" ..
echo "Images für Podman erfolgreich erstellt."
echo "-----------------------------------------------------"


echo "Schritt 3: Bereite Images für containerd vor..."
docker save perf-test-idle:latest | sudo ctr -n k8s.io image import -
docker save perf-test-workload:latest | sudo ctr -n k8s.io image import -
echo "Images für containerd erfolgreich importiert."
echo "-----------------------------------------------------"


echo "Schritt 4: Bereite LXC-Template vor..."
# Lösche altes Template, falls vorhanden, für einen sauberen Start
sudo lxc-destroy -f -n lxc-master-template || true

echo "   ... Erstelle neuen LXC-Container 'lxc-master-template'..."
sudo lxc-create -n lxc-master-template -t download -- -d ubuntu -r jammy -a amd64

echo "   ... Installiere benötigte Software im LXC-Template..."
sudo lxc-start -n lxc-master-template
# Warte kurz, bis der Container vollständig gestartet ist und Netzwerk hat
sleep 15
sudo lxc-attach -n lxc-master-template -- apt-get update
sudo lxc-attach -n lxc-master-template -- apt-get install -y python3 python3-pip
sudo lxc-attach -n lxc-master-template -- pip3 install numpy
sudo lxc-stop -n lxc-master-template
echo "LXC-Template 'lxc-master-template' erfolgreich erstellt und konfiguriert."
echo "-----------------------------------------------------"

echo -e "\nAlle Vorbereitungen abgeschlossen. Die Testumgebung ist bereit."