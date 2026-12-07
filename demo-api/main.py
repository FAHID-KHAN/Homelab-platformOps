import os 
from fastapi import FastAPI

app = FastAPI()
@app.get("/")
def home():
    return { "message": "Hello from Git ops",
            "environment": os.getenv("APP_ENV","local")}

@app.get("/health")
def health():
    return {"status": "ok"}


