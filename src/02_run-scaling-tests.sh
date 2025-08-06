#!/bin/bash
# ==============================================================================
# Skript: 02_run-scaling-tests.sh
# Zweck:  Führt Skalierungstests für verschiedene Container-Technologien durch.
#         Die Ergebnisse werden in einer CSV-Datei gespeichert.
# Hinweis: Dieses Skript ist Teil der Container-Testumgebung für die Masterarbeit "Nutzwertanalyse von Container-Alternativen".
#          Es sollte im Verzeichnis 'container-tests/src' ausgeführt werden.
#          Die Ergebnisse werden im Verzeichnis 'container-tests/results' gespeichert.
# ==============================================================================
# Autor:  Christoph Remus, Matrikel-Nummer 70365030
# Datum:  04.08.2025
# Version: 1.0
# ==============================================================================

OUTFILE="$(dirname "$0")/../results/all-tests.csv"
mkdir -p "$(dirname "$OUTFILE")"
echo "Engine,TestType,Count,StartTime(s),UsedRAM(MB),CPU_Load_1min_after" > "$OUTFILE"

SIZES=(10 50 100) # Ggf. für finale Tests auf 100 erhöhen
RUNTIME_SECONDS=20

# --- Mess- und Hilfsfunktionen (unverändert) ---
function get_mem_avail_kb() { awk '/^MemAvailable:/ {print $2}' /proc/meminfo; }
function get_cpu_load_1min() { uptime | awk -F'load average: ' '{print $2}' | cut -d',' -f1 | tr -d ' '; }
function wait_for_stability() { sleep 3; }

# --- Haupt-Testlogik (angepasst für mehr Flexibilität) ---
function run_test() {
    local engine=$1
    local test_type=$2
    local image=$3
    local command_or_env=$4 # Kann Befehl oder Env-Var sein

    for count in "${SIZES[@]}"; do
        echo "▶️  $engine ($test_type) – Starte $count Container..."
        local ram_before=$(get_mem_avail_kb)
        local start_time=$(date +%s.%N)

        for i in $(seq 1 "$count"); do
            # Baut den spezifischen Start-Befehl für jede Engine
            local start_cmd
            case $engine in
                Docker)   start_cmd="docker run -d --rm ${command_or_env} --name test-$i ${image}" ;;
                Podman)   start_cmd="podman run -d --rm ${command_or_env} --name test-$i ${image}" ;;
                containerd|Kata)
                    local runtime_opt=""
                    if [ "$engine" = "Kata" ]; then runtime_opt="--runtime io.containerd.kata.v2"; fi
                    # Env-Vars für ctr sind komplexer, einfacher ist es, den Befehl direkt zu übergeben
                    start_cmd="sudo ctr -n k8s.io run -d --rm ${runtime_opt} ${image} test-$i sh -c '${command_or_env}'"
                    ;;
                LXC)
                    # LXC ignoriert Docker-Images, Befehl muss direkt ausgeführt werden
                    start_cmd="sudo lxc-copy -n lxc-master-template -N lxc-test-$i -B memory && sudo lxc-start -n lxc-test-$i && sudo lxc-attach -n lxc-test-$i -- ${command_or_env}"
                    ;;
            esac
            eval "$start_cmd" > /dev/null 2>&1 &
        done
        wait

        local end_time=$(date +%s.%N)
        wait_for_stability
        local ram_after=$(get_mem_avail_kb)

        local elapsed=$(echo "$end_time - $start_time" | bc)
        local used_ram_mb=$(( (ram_before - ram_after) / 1024 ))
        local cpu_after=$(get_cpu_load_1min)

        echo "$engine,$test_type,$count,$elapsed,$used_ram_mb,$cpu_after" >> "$OUTFILE"
        echo "Dauer: ${elapsed}s | RAM: ${used_ram_mb}MB | CPU (danach): $cpu_after"

        # Universal Cleanup (für Docker/Podman/ctr --rm)
        # LXC braucht eine spezifische Schleife
        if [ "$engine" = "LXC" ]; then
            echo "   ... Aufräumen von $count LXC-Containern"
            for i in $(seq 1 $count); do sudo lxc-stop -n lxc-test-$i &>/dev/null; sudo lxc-destroy -n lxc-test-$i &>/dev/null; done
        fi
        wait_for_stability
    done
}

# ==============================================================================
#  DEFINITION DER TEST-SZENARIEN
# ==============================================================================
# Test 1: Reiner Skalierungstest (Startzeit)
echo -e "\n--- Test 1: Skalierung (reine Startzeit) ---"
run_test "Docker" "Scaling" "perf-test-idle" "sleep ${RUNTIME_SECONDS}"
run_test "Podman" "Scaling" "localhost/perf-test-idle" "sleep ${RUNTIME_SECONDS}" # Podman braucht oft localhost/
run_test "containerd" "Scaling" "docker.io/library/perf-test-idle:latest" "sleep ${RUNTIME_SECONDS}"
run_test "Kata" "Scaling" "docker.io/library/perf-test-idle:latest" "sleep ${RUNTIME_SECONDS}"
run_test "LXC" "Scaling" "" "sleep ${RUNTIME_SECONDS}" # LXC nutzt sein Template, kein Image

# Test 2: CPU-Workload
echo -e "\n--- Test 2: CPU-Last ---"
CPU_CMD="python3 -c 'import numpy as np; a = np.random.rand(1000, 1000); b = np.random.rand(1000, 1000); c = np.dot(a, b)'"
run_test "Docker" "CPU-Workload" "perf-test-workload" "-e TEST_MODE=cpu" # Setze Env-Var, Dockerfile CMD wird genutzt. Alternativ Befehl direkt übergeben.
# Für Einfachheit & Konsistenz übergeben wir den Befehl für alle gleich:
run_test "Docker" "CPU-Workload" "perf-test-workload" "$CPU_CMD"
run_test "Podman" "CPU-Workload" "localhost/perf-test-workload" "$CPU_CMD"
run_test "containerd" "CPU-Workload" "docker.io/library/perf-test-workload:latest" "$CPU_CMD"
run_test "Kata" "CPU-Workload" "docker.io/library/perf-test-workload:latest" "$CPU_CMD"
# Annahme: Python3 & numpy sind im LXC-Template installiert
run_test "LXC" "CPU-Workload" "" "$CPU_CMD"

# Test 3: RAM-Workload
echo -e "\n--- Test 3: RAM-Last ---"
RAM_CMD="python3 -c 'import numpy as np; a = np.zeros((10000, 10000)); import time; time.sleep(${RUNTIME_SECONDS})'" # Allokiert ca. 800MB
run_test "Docker" "RAM-Workload" "perf-test-workload" "$RAM_CMD"
run_test "Podman" "RAM-Workload" "localhost/perf-test-workload" "$RAM_CMD"
run_test "containerd" "RAM-Workload" "docker.io/library/perf-test-workload:latest" "$RAM_CMD"
run_test "Kata" "RAM-Workload" "docker.io/library/perf-test-workload:latest" "$RAM_CMD"
# Annahme: Python3 & numpy sind im LXC-Template installiert
run_test "LXC" "RAM-Workload" "" "$RAM_CMD"


echo -e "\n Alle Tests abgeschlossen. Ergebnisse in: $OUTFILE"
