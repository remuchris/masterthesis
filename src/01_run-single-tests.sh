#!/bin/bash
# ==============================================================================
# Skript: 01_run-single-tests.sh
# Zweck:  Führt Einzelstart-Performance-Tests für verschiedene Container-Technologien durch.
#         Die Ergebnisse werden in einer CSV-Datei gespeichert.
# Hinweis: Dieses Skript ist Teil der Container-Testumgebung für die Masterarbeit "Nutzwertanalyse von Container-Alternativen".
#          Es sollte im Verzeichnis 'container-tests/src' ausgeführt werden.
#          Die Ergebnisse werden im Verzeichnis 'container-tests/results' gespeichert.
# ==============================================================================
# Autor:  Christoph Remus, Matrikel-Nummer 70365030
# Datum:  04.08.2025
# Version: 1.0
# ==============================================================================
export LC_NUMERIC="C"
set -e

REPETITIONS=30
OUT_FILE="$(dirname "$0")/../results/single-container-performance.csv"
TMP_DATA_FILE=$(mktemp)

echo "Engine,Runs,AvgElapsedTime,StdDevElapsedTime,MinElapsedTime,MaxElapsedTime,AvgUserTime,AvgSystemTime" > "$OUT_FILE"
trap 'rm -f "$TMP_DATA_FILE"' EXIT

function measure_single_start() {
    local engine=$1
    local image=$2
    local command_str=$3
    
    echo "Messe Einzelstarts für: $engine ($REPETITIONS Wiederholungen)..."
    > "$TMP_DATA_FILE"

    for i in $(seq 1 $REPETITIONS); do
        /usr/bin/time -f "%e,%U,%S" \
            -o "$TMP_DATA_FILE" -a \
            bash -c "$command_str"
    done

    # --- Datenanalyse mit bash und bc ---
    # (Code für die Statistik hier unverändert)
    local i=0
    local sum_elapsed=0; local sum_user=0; local sum_system=0
    local min_elapsed=""; local max_elapsed=""
    declare -a elapsed_arr
    while IFS=, read -r elapsed user system; do
        sum_elapsed=$(echo "$sum_elapsed + $elapsed" | bc)
        sum_user=$(echo "$sum_user + $user" | bc)
        sum_system=$(echo "$sum_system + $system" | bc)
        if [[ -z "$min_elapsed" || $(echo "$elapsed < $min_elapsed" | bc) -eq 1 ]]; then min_elapsed=$elapsed; fi
        if [[ -z "$max_elapsed" || $(echo "$elapsed > $max_elapsed" | bc) -eq 1 ]]; then max_elapsed=$elapsed; fi
        elapsed_arr[i]=$elapsed
        i=$((i + 1))
    done < "$TMP_DATA_FILE"
    if [ $i -gt 0 ]; then
        local num_runs=$i
        local avg_elapsed=$(echo "scale=6; $sum_elapsed / $num_runs" | bc)
        local avg_user=$(echo "scale=6; $sum_user / $num_runs" | bc)
        local avg_system=$(echo "scale=6; $sum_system / $num_runs" | bc)
        local sum_sq_diff=0
        for val in "${elapsed_arr[@]}"; do
            local diff=$(echo "$val - $avg_elapsed" | bc)
            sum_sq_diff=$(echo "$sum_sq_diff + ($diff)^2" | bc)
        done
        local stddev_elapsed=$(echo "scale=6; sqrt($sum_sq_diff / $num_runs)" | bc)
        [[ $avg_elapsed == .* ]] && avg_elapsed="0$avg_elapsed"
        [[ $stddev_elapsed == .* ]] && stddev_elapsed="0$stddev_elapsed"
        [[ $min_elapsed == .* ]] && min_elapsed="0$min_elapsed"
        [[ $max_elapsed == .* ]] && max_elapsed="0$max_elapsed"
        [[ $avg_user == .* ]] && avg_user="0$avg_user"
        [[ $avg_system == .* ]] && avg_system="0$avg_system"
        printf "%s,%d,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f\n" \
            "$engine" "$num_runs" "$avg_elapsed" "$stddev_elapsed" "$min_elapsed" "$max_elapsed" "$avg_user" "$avg_system" >> "$OUT_FILE"
    fi
    
    echo "Ergebnisse für $engine in $OUT_FILE gespeichert."
}

# --- Spezialfunktion für LXC ---
function measure_lxc_special() {
    local engine="LXC"
    local command_str="sudo lxc-copy -n lxc-master-template -N lxc-single-test && sudo lxc-start -n lxc-single-test && sleep 2 && sudo lxc-stop -n lxc-single-test && sudo lxc-destroy -f -n lxc-single-test"
    
    # Prüfe erst, ob das Template existiert
    if ! sudo lxc-ls | grep -q "lxc-master-template"; then
        echo "  ❌ LXC-Template 'lxc-master-template' nicht gefunden."
        return 1
    fi
    
    echo "Messe Einzelstarts für: $engine ($REPETITIONS Wiederholungen)..."
    > "$TMP_DATA_FILE"

    local successful_runs=0
    for i in $(seq 1 $REPETITIONS); do
        # Bereinige eventuelle Container-Reste vor dem Test
        sudo lxc-destroy -f -n lxc-single-test 2>/dev/null || true
        
        # Führe LXC-Befehl aus und fange Fehler ab
        if /usr/bin/time -f "%e,%U,%S" \
            -o "$TMP_DATA_FILE" -a \
            bash -c "$command_str" > /dev/null 2>&1; then
            successful_runs=$((successful_runs + 1))
        else
            echo "LXC-Befehl fehlgeschlagen bei Versuch $i"
            # Bereinige eventuelle Container-Reste
            sudo lxc-destroy -f -n lxc-single-test 2>/dev/null || true
        fi
    done
    
    if [ $successful_runs -eq 0 ]; then
        echo "Alle LXC-Versuche fehlgeschlagen."
        return 1
    fi
    
    echo "   $successful_runs von $REPETITIONS LXC-Versuchen erfolgreich."
    # Identische Datenanalyse wie oben
    local i=0; local sum_elapsed=0; local sum_user=0; local sum_system=0; local min_elapsed=""; local max_elapsed=""; declare -a elapsed_arr; while IFS=, read -r elapsed user system; do sum_elapsed=$(echo "$sum_elapsed + $elapsed" | bc); sum_user=$(echo "$sum_user + $user" | bc); sum_system=$(echo "$sum_system + $system" | bc); if [[ -z "$min_elapsed" || $(echo "$elapsed < $min_elapsed" | bc) -eq 1 ]]; then min_elapsed=$elapsed; fi; if [[ -z "$max_elapsed" || $(echo "$elapsed > $max_elapsed" | bc) -eq 1 ]]; then max_elapsed=$elapsed; fi; elapsed_arr[i]=$elapsed; i=$((i + 1)); done < "$TMP_DATA_FILE"; if [ $i -gt 0 ]; then local num_runs=$i; local avg_elapsed=$(echo "scale=6; $sum_elapsed / $num_runs" | bc); local avg_user=$(echo "scale=6; $sum_user / $num_runs" | bc); local avg_system=$(echo "scale=6; $sum_system / $num_runs" | bc); local sum_sq_diff=0; for val in "${elapsed_arr[@]}"; do local diff=$(echo "$val - $avg_elapsed" | bc); sum_sq_diff=$(echo "$sum_sq_diff + ($diff)^2" | bc); done; local stddev_elapsed=$(echo "scale=6; sqrt($sum_sq_diff / $num_runs)" | bc); [[ $avg_elapsed == .* ]] && avg_elapsed="0$avg_elapsed"; [[ $stddev_elapsed == .* ]] && stddev_elapsed="0$stddev_elapsed"; [[ $min_elapsed == .* ]] && min_elapsed="0$min_elapsed"; [[ $max_elapsed == .* ]] && max_elapsed="0$max_elapsed"; [[ $avg_user == .* ]] && avg_user="0$avg_user"; [[ $avg_system == .* ]] && avg_system="0$avg_system"; printf "%s,%d,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f\n" "$engine" "$num_runs" "$avg_elapsed" "$stddev_elapsed" "$min_elapsed" "$max_elapsed" "$avg_user" "$avg_system" >> "$OUT_FILE"; fi
    echo "   Ergebnisse für $engine in $OUT_FILE gespeichert."
}


# ==============================================================================
#  DEFINITION DER TEST-SZENARIEN
# ==============================================================================
IDLE_IMAGE_DOCKER="perf-test-idle"
IDLE_IMAGE_PODMAN="localhost/perf-test-idle"
IDLE_IMAGE_CTR="docker.io/library/perf-test-idle:latest"
SIMPLE_COMMAND="/bin/true"

measure_single_start "Docker" "$IDLE_IMAGE_DOCKER" "docker run --rm $IDLE_IMAGE_DOCKER $SIMPLE_COMMAND"
measure_single_start "Podman" "$IDLE_IMAGE_PODMAN" "podman run --pull=never --rm --tty $IDLE_IMAGE_PODMAN $SIMPLE_COMMAND"
measure_single_start "containerd" "$IDLE_IMAGE_CTR" "sudo ctr -n k8s.io run --rm --tty $IDLE_IMAGE_CTR test-ctr $SIMPLE_COMMAND"
measure_single_start "Kata" "$IDLE_IMAGE_CTR" "sudo ctr -n k8s.io run --rm --runtime io.containerd.kata.v2 --tty $IDLE_IMAGE_CTR test-kata $SIMPLE_COMMAND"

# Spezialbehandlung für LXC
if ! measure_lxc_special; then
    echo "   LXC-Test fehlgeschlagen. Überspringe LXC-Messung."
fi

echo -e "\n Alle Einzeltests abgeschlossen."