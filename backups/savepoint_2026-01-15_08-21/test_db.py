import os
from supabase import create_client
from dotenv import load_dotenv

load_dotenv()

url = os.getenv("SUPABASE_URL")
key = os.getenv("SUPABASE_KEY")
supabase = create_client(url, key)

# Try to fetch from the table
response = supabase.table("job_leads").select("*").execute()
print("Successfully connected to Supabase!")
print(f"Current rows in DB: {len(response.data)}")

