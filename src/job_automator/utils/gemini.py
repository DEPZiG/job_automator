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
