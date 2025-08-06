#!/bin/bash
# ==============================================================================
# Skript: 03_run-security-tests.sh 
# Zweck:  Führt qualitative Sicherheitstests durch und speichert die
#         Ausgabe zuverlässig in einer Log-Datei.
# Hinweis: Dieses Skript ist Teil der Container-Testumgebung für die Masterarbeit "Nutzwertanalyse von Container-Alternativen".
#          Es sollte im Verzeichnis 'container-tests/src' ausgeführt werden.
#          Die Ergebnisse werden in der Datei 'container-tests/results/security-analysis.log' gespeichert.
# ==============================================================================
# Version: 1.0
# Autor:  Christoph Remus, Matrikel-Nummer 70365030
# Datum:  04.08.2025
# ==============================================================================

# Definiert die Ausgabedatei im /results Verzeichnis
OUT_FILE="$(dirname "$0")/../results/security-analysis.log"

# Stellt sicher, dass das results-Verzeichnis existiert
mkdir -p "$(dirname "$OUT_FILE")"

# Löscht die alte Log-Datei für einen sauberen Start
> "$OUT_FILE"

# Befehle, die in jedem Container ausgeführt werden sollen
SECURITY_COMMANDS='
echo "--- [1] User & Prozess-ID ---";
id;
echo;
echo "--- [2] Kernel-Version (Vergleich zum Host) ---";
uname -r;
echo;
echo "--- [3] Linux Capabilities (reduzierte Rechte?) ---";
capsh --print;
echo;
echo "--- [4] Kernel-Meldungen (Zugriff auf Host-dmesg?) ---";
dmesg | head -n 5 || echo "  -> dmesg-Zugriff wie erwartet blockiert.";
echo;
echo "--- [5] Security-Profile (AppArmor/Seccomp) ---";
cat /proc/self/attr/current || echo "  -> Zugriff auf /proc/self/attr/current nicht möglich.";
echo;
echo "--- [6] Dateisystem-Ausbruch (simuliert) ---";
if [ -d /hostfs ]; then
    touch /hostfs/tmp/container_breakout_test && \
    echo "  ->  SCHREIBZUGRIFF AUF HOST-DATEISYSTEM MÖGLICH!" && \
    rm /hostfs/tmp/container_breakout_test || \
    echo "  ->  Schreibzugriff auf Host-Dateisystem wie erwartet blockiert.";
else
    echo "  -> Test nicht anwendbar (Host-FS nicht gemountet).";
fi
'

# Images
IMAGE_WORKLOAD="perf-test-workload"
IMAGE_PODMAN="localhost/perf-test-workload"
IMAGE_CTR="docker.io/library/perf-test-workload:latest"

# --- Haupt-Testfunktion ---
function run_security_test() {
    local engine_name=$1
    local full_command=$2
    local result_output

    echo "▶️  Sicherheitstest für: $engine_name (Ergebnisse in $OUT_FILE)"

    # Fange die Ausgabe (stdout und stderr) in einer Variable ab
    result_output=$(eval "$full_command" 2>&1)

    # Schreibe den Header und die gefangene Ausgabe in die Log-Datei
    {
        echo "======================================================="
        echo "## Sicherheitstest für: $engine_name"
        echo "======================================================="
        # Verwende printf für eine sichere Ausgabe der Variable
        printf "%s\n\n" "$result_output"
    } >> "$OUT_FILE"
}

# ==============================================================================
#  TESTDURCHFÜHRUNG
# ==============================================================================

# --- Docker ---
run_security_test "Docker" "sudo docker run --rm -i -v /:/hostfs ${IMAGE_WORKLOAD} bash -c '${SECURITY_COMMANDS}'"

# --- Podman ---
run_security_test "Podman (root)" "sudo podman run --pull=never --rm -i -v /:/hostfs ${IMAGE_PODMAN} bash -c '${SECURITY_COMMANDS}'"

# --- containerd (ohne --tty für saubere Umleitung) ---
run_security_test "containerd" "sudo ctr -n k8s.io run --rm ${IMAGE_CTR} test-sec bash -c '${SECURITY_COMMANDS}'"

# --- Kata Containers (ohne --tty für saubere Umleitung) ---
run_security_test "Kata Containers" "sudo ctr -n k8s.io run --rm --runtime io.containerd.kata.v2 ${IMAGE_CTR} test-sec-kata bash -c '${SECURITY_COMMANDS}'"

# --- LXC ---
LXC_CMD="
    temp_container='lxc-sec-test';
    sudo lxc-copy -n lxc-master-template -N \$temp_container > /dev/null && \
    sudo lxc-start -n \$temp_container > /dev/null && \
    sudo lxc-attach -n \$temp_container -- bash -c '${SECURITY_COMMANDS}'; \
    sudo lxc-destroy -f -n \$temp_container > /dev/null;
"
run_security_test "LXC" "$LXC_CMD"


# --- Berechtigungen anpassen ---
# Gib dem Benutzer, der das sudo-Skript gestartet hat, die Eigentümerschaft an der Log-Datei
if [ -n "$SUDO_USER" ]; then
    chown "$SUDO_USER":"$SUDO_USER" "$OUT_FILE"
fi

echo "Alle Sicherheitstests abgeschlossen. Ergebnisse wurden in die Datei '$OUT_FILE' geschrieben."