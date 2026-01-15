import os
import pdfplumber
from dotenv import load_dotenv
from supabase import create_client, Client
import logging
import google.genai as genai  # <-- new package

# -------------------------------
# Logging
# -------------------------------
logging.basicConfig(
    filename="/home/keizan/job-automator/brain.log",
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S"
)
# -------------------------------
# Load environment variables
# -------------------------------
load_dotenv(dotenv_path="/home/keizan/job-automator/.env")

# -------------------------------
# Configure Gemini
# -----------------------------
def configure_gemini():
    api_key = os.getenv("GEMINI_API_KEY")
    if not api_key:
        raise ValueError("❌ GEMINI_API_KEY not found in .env file.")
    client = genai.Client(api_key=api_key)
    return client

import os
import pdfplumber
import logging
from list_aval_gemini_model import get_supported_model

# -------------------------------
# Extract Resume Text
# -------------------------------
def extract_text_from_pdf(pdf_path: str) -> str:
    logging.info(f"Extracting text from PDF: {pdf_path}")

    # ✅ Error handling for missing file
    if not os.path.exists(pdf_path):
        logging.error(f"PDF file not found: {pdf_path}")
        raise FileNotFoundError(f"❌ PDF file not found: {pdf_path}")

    text = ""
    try:
        with pdfplumber.open(pdf_path) as pdf:
            for page in pdf.pages:
                page_text = page.extract_text()
                if page_text:
                    text += page_text + "\n"
        logging.info("Resume text extraction complete.")
    except Exception as e:
        logging.error(f"Failed to extract text from PDF: {e}")
        raise

    return text.strip()

# -------------------------------
# Build Prompt
# -------------------------------
def build_prompt(resume_text: str) -> str:
    return f"""
    ROLE: Act as an expert Technical Recruiter and ATS Optimization Specialist.
    TASK: Analyze the provided Resume and extract the most high-impact search terms.
    OUTPUT: Return ONLY a comma-separated list of the 10 most searchable terms.
    RESUME DATA:
    {resume_text}
    """

# -------------------------------
# Extract Keywords
# -------------------------------
def extract_keywords(resume_text: str) -> str:
    client = configure_gemini()
    # ✅ Automatically pick a valid model from helper script
    model_name = get_supported_model()
    logging.info(f"Using Gemini model: {model_name}")

    prompt = build_prompt(resume_text)
    response = client.models.generate_content(
        model=model_name,
        contents=prompt
    )

    keywords = response.text.strip()
    logging.info(f"Keywords extracted: {keywords}")
    return keywords
# -------------------------------
# Save Keywords to Supabase
# -------------------------------
def save_keywords_to_supabase(candidate_name: str, keywords: str):
    url = os.getenv("SUPABASE_URL")
    key = os.getenv("SUPABASE_KEY")
    if not url or not key:
        logging.error("SUPABASE_URL or SUPABASE_KEY not found in .env file.")
        raise ValueError("❌ SUPABASE_URL or SUPABASE_KEY not found in .env file.")
    
    supabase: Client = create_client(url, key)
    logging.info("Connected to Supabase client.")

    data = {
        "candidate_name": candidate_name,
        "keywords": keywords
    }
    
    response = supabase.table("resume_keywords").insert(data).execute()
    logging.info(f"Inserted keywords into Supabase for {candidate_name}. Response: {response}")
    print("✅ Keywords inserted into Supabase:", response)

# -------------------------------
# Main Workflow
# -------------------------------
if __name__ == "__main__":
    try:
        pdf_path = "/home/keizan/job-automator/Deepak_resume.pdf"
        candidate_name = "Deepak Regimon"
        
        resume_text = extract_text_from_pdf(pdf_path)
        keywords = extract_keywords(resume_text)
        save_keywords_to_supabase(candidate_name, keywords)
        
        logging.info("Workflow completed successfully.")
    except Exception as e:
        logging.error(f"Workflow failed: {e}")
        print(f"❌ Error: {e}")
