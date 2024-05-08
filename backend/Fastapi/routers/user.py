from fastapi import APIRouter, HTTPException
from pydantic import BaseModel




router = APIRouter(prefix="/user",
                   tags = ["user"],
                   responses={404: {"message": "no encontrado"}})

def search_user(id: int):
    for user in users_list:
        if user.id == id:
            return user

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


@router.get("/{id}")
async def user(id: int):
    return search_user(id)

@router.get("/")
async def user(id: int):
    return search_user(id)
    
    
@router.post("/", status_code=201)
async def user(user: User):
    if type(search_user(user.id)) == User:
        raise HTTPException(status_code=477, detail = "El usuario ya existe")
        
    else:
        users_list.append(user)
        return {f"se ha creado el usuario {user.name}"}, user
        found = True

@router.put("/")
async def users(user: User):
    
    found = False
    
    for index, saves_user in enumerate(users_list):
        if saves_user.id == user.id:
            users_list[index] = user
            return {f"se ha actualizado el usruario {user.name}"}, user
            found = True
    if not found:
        return {"ERROR":"El usuario no existe"}

@router.delete("/{id}")
async def user(id: int):
    
    found = False
    
    for index, saves_user in enumerate(users_list):
        if saves_user.id == id:
            del users_list[index]
            return {"OK":f"El usuario id {id} ha sido eliminado"}
            found = True
    if not found:
        return {"ERROR":"El usuario no existe"} 