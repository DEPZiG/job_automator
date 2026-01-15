#!/usr/bin/env bash
set -euo pipefail

# Ensure src is on PYTHONPATH
export PYTHONPATH="$(pwd)/src:${PYTHONPATH:-}"

# Provide a safe default resume path if RESUME_PATH is not set
export RESUME_PATH="${RESUME_PATH:-$HOME/job_automator_backups/Deepak_resume.pdf}"

python -m job_automator.brain "$@"
