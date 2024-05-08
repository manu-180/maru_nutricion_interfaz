from fastapi import APIRouter
from pydantic import BaseModel

router = APIRouter(prefix="/users",
                   tags = ["users"],
                   responses={404: {"message": "no encontrado"}})

class User(BaseModel): 
        name: str
        surname: str
        url: str
        age: int
        id: int

users_list = [
             User(name="Manuel", surname="Navarro", url="https://manunv.com", age=26, id=1),
             User(name="nacho", surname="coca", url="https://coquita.com", age=24, id=2),
             User(name="ian", surname="reiken", url="https://reiken.com", age=23, id=3)
             ]


@router.get("/")
async def users():
    return users_list




