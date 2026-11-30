#!/usr/bin/env bash
set -euo pipefail

# SeekTrack Linux Startup Script
# Equivalent of start.ps1 for Debian 12 / Linux:
#   1. Starts the hardware attestation agent on port 7890 (if not already running).
#   2. Ensures host recordings directory exists.
#   3. Starts Docker services using docker-compose.linux.yml.

AGENT_PORT="${1:-7890}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.linux.yml"
AGENT_BIN="${SCRIPT_DIR}/seektrack"
AGENT_PY="${SCRIPT_DIR}/generate_license/fingerprint_collector.py"
AGENT_LOG="/tmp/seektrack_agent.log"

if [ ! -f "$COMPOSE_FILE" ]; then
    echo "[ERROR] docker-compose.linux.yml not found at: $COMPOSE_FILE" >&2
    exit 1
fi

# ─── Step 1: Start attestation agent (if not already listening) ──────────────
echo "[1/2] Checking attestation agent on port ${AGENT_PORT}..."

if ss -tln 2>/dev/null | grep -q ":${AGENT_PORT} "; then
    echo "      Agent already listening on port ${AGENT_PORT} — skipping launch."
else
    if [ -x "$AGENT_BIN" ]; then
        echo "      Starting binary ${AGENT_BIN} --agent ${AGENT_PORT}..."
        nohup "$AGENT_BIN" --agent "$AGENT_PORT" >"$AGENT_LOG" 2>&1 &
    elif [ -f "$AGENT_PY" ]; then
        echo "      Starting python3 ${AGENT_PY} --agent ${AGENT_PORT}..."
        nohup python3 "$AGENT_PY" --agent "$AGENT_PORT" >"$AGENT_LOG" 2>&1 &
    else
        echo "[ERROR] Neither seektrack binary nor $AGENT_PY found." >&2
        exit 1
    fi

    sleep 2
    if ! ss -tln 2>/dev/null | grep -q ":${AGENT_PORT} "; then
        echo "[ERROR] Agent failed to start on port ${AGENT_PORT}. Check $AGENT_LOG" >&2
        exit 1
    fi
    echo "      Agent started successfully (log: $AGENT_LOG)."
fi

# ─── Step 2: Start Docker services ───────────────────────────────────────────
echo "[2/2] Starting Docker services..."
docker compose -f "$COMPOSE_FILE" up -d

echo "Services started successfully."
