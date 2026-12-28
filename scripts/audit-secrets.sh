set -euo pipefail
cd "$(dirname "$0")/.."
command -v gitleaks >/dev/null || { echo 'Install Gitleaks to audit this project.' >&2; exit 2; }
if git rev-parse --verify HEAD >/dev/null 2>&1; then
    gitleaks git --redact=100 --no-banner --log-opts='--all --reflog' .
else
    echo 'No Git commits to scan.'
fi
gitleaks dir --redact=100 --no-banner .
