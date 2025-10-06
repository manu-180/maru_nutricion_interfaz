from fastapi import FastAPI
from pydantic import BaseModel
from google.oauth2 import service_account
from googleapiclient.discovery import build
import os

app = FastAPI()

# Cargamos la clave desde una variable de entorno (para producción segura)
SERVICE_ACCOUNT_FILE = "clave.json"
PACKAGE_NAME = "com.manuelnavarro.tallerdeceramica"

credentials = service_account.Credentials.from_service_account_file(
    SERVICE_ACCOUNT_FILE,
    scopes=["https://www.googleapis.com/auth/androidpublisher"]
)

service = build("androidpublisher", "v3", credentials=credentials)

class VerificacionRequest(BaseModel):
    purchase_token: str
    subscription_id: str

@app.post("/verificar")
def verificar_suscripcion(data: VerificacionRequest):
    try:
        request = service.purchases().subscriptions().get(
            packageName=PACKAGE_NAME,
            subscriptionId=data.subscription_id,
            token=data.purchase_token
        )
        response = request.execute()
        activa = response.get("paymentState", -1) == 1
        return {"activa": activa}
    except Exception as e:
        return {"activa": False}
