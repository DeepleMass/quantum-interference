#!/usr/bin/env bash
# cli-proxy.sh — lokale Replikation der CI-Pipeline (.github/workflows/ci.yml).
# Aufruf: ./scripts/cli-proxy.sh (Repo-Root oder von anywhere; cd wird innen gesetzt).
set -euo pipefail

cd "$(dirname "$0")/.."

# --- conda deaktivieren, falls aktiv (zsh startet per Default mit base) ---
# No-op, wenn der User bereits deaktiviert hat. Grund: uv venv / maturin / pyo3
# sollen nicht gegen das conda-Python bauen.
if [ -n "${CONDA_PREFIX:-}" ] || [ -n "${CONDA_DEFAULT_ENV:-}" ]; then
    echo "cli-proxy: conda aktiv (${CONDA_DEFAULT_ENV:-$CONDA_PREFIX}) -> deaktiviere"
    _conda_prefix="${CONDA_PREFIX:-}"
    _conda_exe="${CONDA_EXE:-$(command -v conda 2>/dev/null || true)}"
    if [ -n "$_conda_exe" ]; then
        eval "$("$_conda_exe" shell.posix hook)" 2>/dev/null || true
        while [ -n "${CONDA_PREFIX:-}" ]; do
            conda deactivate 2>/dev/null || break
        done
    fi
    # Fallback: Env-Pfad aus PATH entfernen, CONDA-Variablen leeren
    if [ -n "$_conda_prefix" ]; then
        PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -v "^$_conda_prefix" | paste -sd: - || true)"
        export PATH
    fi
    unset CONDA_PREFIX CONDA_DEFAULT_ENV CONDA_PROMPT_MODIFIER CONDA_SHLVL CONDA_EXE CONDA_PYTHON_EXE
    hash -r 2>/dev/null || true
    echo "cli-proxy: conda deaktiviert; python3 -> $(command -v python3 || echo 'nicht gefunden')"
    unset _conda_prefix _conda_exe
fi

# --- Python-Umgebung: gepinnt auf 3.13 wie CI (setup-python "3.13"); pyo3 0.22
#     kann max. Python 3.13 (homebrew 3.15 / uv-default 3.14 schlagen fehl) ---
uv venv --python 3.13 --clear .venv
export VIRTUAL_ENV="$PWD/.venv"
export PATH="$VIRTUAL_ENV/bin:$PATH"
uv pip install maturin ruff pytest numpy "qiskit>=2.1,<2.2"
# pyo3 (cargo test --workspace baut auch den Binding-Crate) soll denselben
# Interpreter nutzen, nicht whatever python3 im PATH zuerst gefunden wird:
export PYO3_PYTHON="$VIRTUAL_ENV/bin/python"

# --- rust-checks ---
cargo fmt --all --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --release

# --- python-checks ---
(cd packages/qsim && maturin develop --release)
pytest packages/qsim/tests -m "not slow" -v
ruff check .
ruff format --check .

# --- build ---
(cd packages/qsim && maturin build --release)
