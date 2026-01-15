#!/usr/bin/env bash
set -euo pipefail
cd ~/job_automator

echo "1/12: creating branch chore/organize-repo"
git fetch origin
git checkout -b chore/organize-repo

echo "2/12: creating folders"
mkdir -p src/job_automator/utils tests scripts logs data db

echo "3/12: moving source files (using git mv with fallbacks)"
git mv brain.py src/job_automator/brain.py 2>/dev/null || { mv brain.py src/job_automator/brain.py && git add src/job_automator/brain.py; }
git mv list_aval_gemini_model.py src/job_automator/utils/gemini.py 2>/dev/null || { mv list_aval_gemini_model.py src/job_automator/utils/gemini.py && git add src/job_automator/utils/gemini.py; }
git mv test_db.py tests/test_db.py 2>/dev/null || { mv test_db.py tests/test_db.py && git add tests/test_db.py; }
git mv backup_project.sh scripts/backup_project.sh 2>/dev/null || { mv backup_project.sh scripts/backup_project.sh && git add scripts/backup_project.sh; }

echo "4/12: move log into logs/"
if git ls-files --error-unmatch brain.log >/dev/null 2>&1; then
  git mv brain.log logs/brain.log
else
  if [ -f brain.log ]; then
    mkdir -p logs
    mv brain.log logs/brain.log
    git add logs/brain.log
  fi
fi

echo "5/12: stop tracking large/personal artifacts"
git rm -r --cached backups || true
git rm --cached savepoint_2026-01-15_08-21.tar.gz || true
git rm --cached Deepak_resume.pdf || true

echo "6/12: move large artifacts out to ~/job_automator_backups"
mkdir -p ~/job_automator_backups
mv backups ~/job_automator_backups/ 2>/dev/null || echo "backups not present or already moved"
mv savepoint_2026-01-15_08-21.tar.gz ~/job_automator_backups/ 2>/dev/null || echo "savepoint tar not present or already moved"
mv Deepak_resume.pdf ~/job_automator_backups/ 2>/dev/null || echo "resume not present or already moved"

echo "7/12: create package files and helpers"
mkdir -p src/job_automator/utils
cat > src/job_automator/__init__.py <<'PYINIT'
__version__ = "0.1.0"
PYINIT

cat > scripts/run_brain.sh <<'RUNSH'
#!/usr/bin/env bash
set -euo pipefail
export PYTHONPATH="$(pwd)/src:$PYTHONPATH"
python -m job_automator.brain "$@"
RUNSH
chmod +x scripts/run_brain.sh

echo "8/12: create .env.example, .gitignore, .pre-commit-config.yaml"
cat > .env.example <<'ENVEX'
GEMINI_API_KEY=your_gemini_api_key_here
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_KEY=your-service-role-or-anon-key
RESUME_PATH=
CANDIDATE_NAME=Deepak Regimon
ENVEX

cat > .gitignore <<'GITIGNORE'
# Python
__pycache__/
*.py[cod]
*.pyo
*.pyd
*.python-version

# Virtual environments
venv/
.venv/
env/
ENV/
.ENV/
venv.bak/
pip-wheel-metadata/

# Environment / secret files
.env
.env.*
.env.local
.env.production
secrets.*
credentials.*
*.key
*.pem

# Backups, logs, archives, and large artifacts
backups/
logs/
*.tar.gz
*.tgz
*.zip
*.sqlite3
*.db
*.log
*.bak

# OS & editor files
.DS_Store
Thumbs.db
*.swp
*.swo

# IDEs
.vscode/
.idea/
*.iml

# Node
node_modules/

# Misc
*.tmp
*.cache
GITIGNORE

cat > .pre-commit-config.yaml <<'PRECOMMIT'
repos:
- repo: https://github.com/pre-commit/pre-commit-hooks
  rev: v4.4.0
  hooks:
    - id: trailing-whitespace
    - id: end-of-file-fixer
    - id: check-yaml
    - id: check-added-large-files
      args: ['--maxkb=200']

- repo: https://github.com/Yelp/detect-secrets
  rev: v1.4.0
  hooks:
    - id: detect-secrets
      args: ['--baseline', '.secrets.baseline']
PRECOMMIT

echo "9/12: create src files (paste contents for brain.py and gemini.py)"
# write gemini util
cat > src/job_automator/utils/gemini.py <<'GEMINI'
import os
import google.genai as genai

def configure_gemini(api_key: str | None = None):
    api_key = api_key or os.getenv("GEMINI_API_KEY")
    if not api_key:
        raise ValueError("GEMINI_API_KEY not set in environment.")
    client = genai.Client(api_key=api_key)
    return client

def get_supported_model(client = None):
    client = client or configure_gemini()
    for m in client.models.list():
        supported = getattr(m, "supported_methods", []) or []
        if "generate_content" in supported:
            return m.name
    raise ValueError("No model found that supports generate_content.")
GEMINI

# write brain.py (short version will be written by user if needed)
cat > src/job_automator/brain.py <<'BRAIN'
#!/usr/bin/env python3
from pathlib import Path
import os
import logging
import pdfplumber
from dotenv import load_dotenv
from supabase import create_client, Client

try:
    from job_automator.utils.gemini import get_supported_model, configure_gemini
except Exception:
    from .utils.gemini import get_supported_model, configure_gemini

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DOTENV_PATH = PROJECT_ROOT / ".env"
LOG_DIR = PROJECT_ROOT / "logs"
LOG_DIR.mkdir(parents=True, exist_ok=True)
LOG_FILE = LOG_DIR / "brain.log"

logging.basicConfig(
    filename=str(LOG_FILE),
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S"
)

if DOTENV_PATH.exists():
    load_dotenv(dotenv_path=str(DOTENV_PATH))
else:
    load_dotenv()

def extract_text_from_pdf(pdf_path: str) -> str:
    logging.info(f"Extracting text from PDF: {pdf_path}")
    pdf_path = Path(pdf_path)
    if not pdf_path.exists():
        logging.error(f"PDF file not found: {pdf_path}")
        raise FileNotFoundError(f"PDF file not found: {pdf_path}")

    text = ""
    with pdfplumber.open(str(pdf_path)) as pdf:
        for page in pdf.pages:
            page_text = page.extract_text()
            if page_text:
                text += page_text + "\n"
    return text.strip()

def build_prompt(resume_text: str) -> str:
    return f\"\"\"ROLE: Act as an expert Technical Recruiter and ATS Optimization Specialist.
TASK: Analyze the provided Resume and extract the most high-impact search terms.
OUTPUT: Return ONLY a comma-separated list of the 10 most searchable terms.
RESUME DATA:
{resume_text}
\"\"\"

def extract_keywords(resume_text: str) -> str:
    client = configure_gemini()
    model_name = get_supported_model(client)
    prompt = build_prompt(resume_text)
    response = client.models.generate_content(
        model=model_name,
        contents=prompt
    )
    return response.text.strip()

def save_keywords_to_supabase(candidate_name: str, keywords: str):
    url = os.getenv("SUPABASE_URL")
    key = os.getenv("SUPABASE_KEY")
    if not url or not key:
        raise ValueError("SUPABASE_URL or SUPABASE_KEY not found in environment.")
    supabase: Client = create_client(url, key)
    supabase.table("resume_keywords").insert({
        "candidate_name": candidate_name,
        "keywords": keywords
    }).execute()

def main(resume_path: str | None = None, candidate_name: str = "Candidate"):
    resume_path = resume_path or os.getenv("RESUME_PATH") or str(PROJECT_ROOT / "data" / "Deepak_resume.pdf")
    resume_text = extract_text_from_pdf(resume_path)
    keywords = extract_keywords(resume_text)
    save_keywords_to_supabase(candidate_name, keywords)

if __name__ == "__main__":
    main()
BRAIN

echo "10/12: stage & commit"
git add -A
git commit -m "chore: reorganize project into src/, scripts/, tests/; move logs and backups out; add .env.example and pre-commit config" || echo "Nothing to commit or commit failed."

echo "11/12: push branch and create PR (attempt)"
git push -u origin chore/organize-repo
if command -v gh >/dev/null 2>&1; then
  gh pr create --fill --title "chore: reorganize repository layout" --body "Move sources into src/, scripts into scripts/, move backups out of repo, add .env.example and run helper."
else
  echo "gh CLI not found; branch pushed. Create a PR on GitHub manually from chore/organize-repo."
fi

echo "12/12: installing pre-commit hooks locally (best-effort)"
python3 -m pip install --user pre-commit detect-secrets >/dev/null || true
export PATH="$HOME/.local/bin:$PATH"
pre-commit install || true
pre-commit run --all-files || true

echo "Done. Review the branch 'chore/organize-repo' on GitHub. Large artifacts were moved to ~/job_automator_backups"
