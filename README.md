# Anhang B: Skripte zur Performanz- und Funktionsanalyse

Dieses Verzeichnis enthält alle Skripte und Konfigurationsdateien, die zur Durchführung der in der Arbeit beschriebenen Performanz- und Funktionsanalysen verwendet wurden.

**Autor:** Christoph Remus
**Datum:** August 2025
**Masterarbeit:**  Nutzwertanalyse von Container-Alternativen 

---

### **Hinweis zum Einsatz von KI-Werkzeugen**

Die konzeptionelle Planung aller Testfälle sowie die Erstellung der grundlegenden Skript-Architektur erfolgte durch den Verfasser. Zur Beschleunigung der Implementierung sowie zur iterativen Validierung und Fehlersuche (Debugging) des Codes wurden KI-gestützte Entwicklungswerkzeuge eingesetzt.

Hierbei kamen **GitHub Copilot (Enterprise)** zur Code-Vervollständigung und **Gemini (Google)** als Dialogpartner zur Lösung spezifischer Implementierungs-Herausforderungen und zur Optimierung von Befehlsketten zum Einsatz. Die finale Verantwortung für die korrekte Funktionsweise, die Logik und die Validität der Skripte und der daraus resultierenden Messergebnisse lag zu jeder Zeit beim Verfasser.

---
## Images 
Die Dockerfiles für das Buildskript liegen in /containertests/images. 

## 🔬 Übersicht der Skripte

- **`00_build-and-prepare.sh`**:
    - **Zweck:** Baut und konfiguriert die gesamte Testumgebung. **Dieses Skript muss vor allen anderen Tests ausgeführt werden.**

- **`01_run-single-tests.sh`**:
    - **Zweck:** Misst die Performance (Startzeit, CPU-Last) beim sequenziellen Start eines einzelnen Containers.

- **`02_run-scaling-tests.sh`**:
    - **Zweck:** Misst die Skalierbarkeit (Gesamtdauer, Systemlast, RAM-Verbrauch) beim parallelen Start von 10, 50 und 100 Containern.

- **`03_run-security-tests.sh`**:
    - **Zweck:** Führt qualitative Tests zur Isolation von Kernel, User-Rechten und System Calls durch.

- **`04_run-sbom-tests.sh`**:
    - **Zweck:** Testet die Kompatibilität der Container-Technologien mit modernen SBOM-Werkzeugen (Software Bill of Materials).

- **`99_cleanup.sh`**:
    - **Zweck:** Bereinigt die Testumgebung vollständig.

## Voraussetzungen & Ausführung

### Voraussetzungen

- **Betriebssystem:** Ubuntu Server 22.04 LTS (oder neuer)
- **Software:** Docker, Podman, containerd, Kata Containers, LXC, R, bc

### Ergebnisse 
Nach der Ausführung befinden sich die Ergebnisse in /containertests/results. 

### Ausführungsworkflow

Die Skripte befinden sich im `/src`-Verzeichnis und müssen von dort mit `root`-Rechten ausgeführt werden.

```bash
# In das Verzeichnis der Skripte wechseln
cd /containertests/src/

# 1. Umgebung vorbereiten
sudo bash 00_build-and-prepare.sh

# 2. Gewünschte Tests ausführen
sudo bash 01_run-single-tests.sh
sudo bash 02_run-scaling-tests.sh
sudo bash 03_run-security-tests.sh
sudo bash 04_run-sbom-tests.sh

# 3. Umgebung nach den Tests bereinigen
sudo bash 99_cleanup.sh



