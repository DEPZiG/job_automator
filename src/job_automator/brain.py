#!/usr/bin/env python3
"""
Main workflow: extract resume text, call Gemini to extract keywords,
and save to Supabase.
"""
from pathlib import Path
import os
import logging
import pdfplumber
from dotenv import load_dotenv
from supabase import create_client, Client

# import helper(s) from utils; support running as module or script
try:
    from job_automator.utils.gemini import get_supported_model, configure_gemini
except Exception:
    from .utils.gemini import get_supported_model, configure_gemini

# compute project root (repo root)
PROJECT_ROOT = Path(__file__).resolve().parents[2]
DOTENV_PATH = PROJECT_ROOT / ".env"
LOG_DIR = PROJECT_ROOT / "logs"
LOG_DIR.mkdir(parents=True, exist_ok=True)
LOG_FILE = LOG_DIR / "brain.log"

# Logging
logging.basicConfig(
    filename=str(LOG_FILE),
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S"
)

# Load environment variables from repo .env if present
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
    try:
        with pdfplumber.open(str(pdf_path)) as pdf:
            for page in pdf.pages:
                page_text = page.extract_text()
                if page_text:
                    text += page_text + "\n"
        logging.info("Resume text extraction complete.")
    except Exception as e:
        logging.error(f"Failed to extract text from PDF: {e}")
        raise

    return text.strip()

def build_prompt(resume_text: str) -> str:
    return f"""ROLE: Act as an expert Technical Recruiter and ATS Optimization Specialist.
TASK: Analyze the provided Resume and extract the most high-impact search terms.
OUTPUT: Return ONLY a comma-separated list of the 10 most searchable terms.
RESUME DATA:
{resume_text}
"""

def extract_keywords(resume_text: str) -> str:
    client = configure_gemini()
    model_name = get_supported_model(client)
    logging.info(f"Using Gemini model: {model_name}")

    prompt = build_prompt(resume_text)
    response = client.models.generate_content(
        model=model_name,
        contents=prompt
    )
    keywords = response.text.strip()
    logging.info(f"Keywords extracted: {keywords}")
    return keywords

def save_keywords_to_supabase(candidate_name: str, keywords: str):
    url = os.getenv("SUPABASE_URL")
    key = os.getenv("SUPABASE_KEY")
    if not url or not key:
        logging.error("SUPABASE_URL or SUPABASE_KEY not found in environment.")
        raise ValueError("SUPABASE_URL or SUPABASE_KEY not found in environment.")

    supabase: Client = create_client(url, key)
    logging.info("Connected to Supabase client.")

    data = {
        "candidate_name": candidate_name,
        "keywords": keywords
    }

    response = supabase.table("resume_keywords").insert(data).execute()
    logging.info(f"Inserted keywords into Supabase for {candidate_name}. Response: {response}")
    print("✅ Keywords inserted into Supabase:", response)

def main(resume_path: str | None = None, candidate_name: str = "Candidate"):
    resume_path = resume_path or os.getenv("RESUME_PATH") or str(PROJECT_ROOT / "data" / "Deepak_resume.pdf")
    resume_text = extract_text_from_pdf(resume_path)
    keywords = extract_keywords(resume_text)
    save_keywords_to_supabase(candidate_name, keywords)
    logging.info("Workflow completed successfully.")

if __name__ == "__main__":
    try:
        pdf_path = os.getenv("RESUME_PATH")
        candidate_name = os.getenv("CANDIDATE_NAME", "Deepak Regimon")
        main(resume_path=pdf_path, candidate_name=candidate_name)
    except Exception as e:
        logging.error(f"Workflow failed: {e}")
        print(f"❌ Error: {e}")
