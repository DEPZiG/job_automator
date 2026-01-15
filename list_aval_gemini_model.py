import os
import google.genai as genai
from dotenv import load_dotenv

load_dotenv("/home/keizan/job-automator/.env")

def get_supported_model():
    client = genai.Client(api_key=os.getenv("GEMINI_API_KEY"))
    for m in client.models.list():
        if "generate_content" in m.supported_methods:
            return m.name
    raise ValueError("❌ No model found that supports generate_content.")
