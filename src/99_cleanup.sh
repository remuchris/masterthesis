#!/bin/bash
# ==============================================================================
# Skript: 99_cleanup.sh 
# Zweck:  Bereinigt die Testumgebung vollständig und fehlertolerant.
# Hinweis: Dieses Skript sollte am Ende der Testreihe ausgeführt werden, um alle
#          Ressourcen zu bereinigen und die Umgebung in einen sauberen Zustand zu versetzen.
#          Es sollte im Verzeichnis 'container-tests/src' ausgeführt werden.
#          Die Ergebnisse werden nicht gelöscht, um eine spätere Analyse zu ermöglichen.
# ==============================================================================
# Autor:  Christoph Remus, Matrikel-Nummer 70365030
# Datum:  04.08.2025
# Version: 1.0
# ==============================================================================

echo "Beginne mit der Bereinigung der Testumgebung..."

# --- Container stoppen und löschen ---
echo "-----------------------------------------------------"
echo "Stoppe und lösche Docker-Container (mit 'kill')..."
# Verwende eine for-Schleife und 'docker kill' für maximale Robustheit
for id in $(docker ps -a --filter "name=test-" -q); do
    docker kill "$id" >/dev/null 2>&1 || true
    docker rm "$id" >/dev/null 2>&1 || true
done
for id in $(docker ps -a --filter "name=network-target-c2" -q); do
    docker kill "$id" >/dev/null 2>&1 || true
    docker rm "$id" >/dev/null 2>&1 || true
done

echo "-----------------------------------------------------"
echo "Stoppe und lösche Podman-Container..."
sudo podman ps -a --filter "name=test-" -q | xargs -r sudo podman rm -f || true
sudo podman ps -a --filter "name=network-target-c2" -q | xargs -r sudo podman rm -f || true

echo "-----------------------------------------------------"
echo "Lösche containerd-Tasks und -Container..."
# || true wird hinzugefügt, um "nicht gefunden"-Fehler zu ignorieren
sudo ctr -n k8s.io tasks ls -q | xargs -r sudo ctr -n k8s.io tasks kill -s 9 || true
sudo ctr -n k8s.io containers list -q | xargs -r sudo ctr -n k8s.io containers delete || true

echo "-----------------------------------------------------"
echo "Lösche LXC-Test-Container und -Template..."
sudo lxc-ls -1 | grep -E "lxc-test-|lxc-single-test|lxc-sec-test|lxc-manual-test" | xargs -r -I {} sudo lxc-destroy -f -n {} || true
sudo lxc-destroy -f -n lxc-master-template || true

# --- Images löschen ---
echo "-----------------------------------------------------"
echo "Lösche Docker-Images..."
docker rmi -f perf-test-idle perf-test-workload || true

echo "-----------------------------------------------------"
echo "Lösche Podman-Images..."
sudo podman rmi -f localhost/perf-test-idle localhost/perf-test-workload || true

echo "-----------------------------------------------------"
echo "Lösche containerd-Images..."
sudo ctr -n k8s.io image rm docker.io/library/perf-test-idle:latest || true
sudo ctr -n k8s.io image rm docker.io/library/perf-test-workload:latest || true

# --- Ergebnisdateien löschen ---
#echo "🗑️  Lösche generierte Ergebnisdateien..."
#rm -f results/*.csv
#rm -f results/*.png
#echo "-----------------------------------------------------"

echo -e "\nBereinigung abgeschlossen."