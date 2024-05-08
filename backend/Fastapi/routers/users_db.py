from fastapi import APIRouter, HTTPException
from db.models.user import User
from db.schemas.user import *
from db.client import client
from bson import ObjectId 

router = APIRouter(prefix="/userdb")


@router.post("/")
async def user(user:User):
    if type(search_user("email",user.email)) == User:
        raise HTTPException(status_code=400, detail="ERROR EL USUARIO YA EXISTE")   
    dict_user = dict(user)
    del dict_user["id"]
    
    id = client.users.insert_one(dict_user).inserted_id
    new_user = user_schema(client.users.find_one({"_id":id}))
    return User(**new_user)


@router.delete("/{id}")
async def user(id:str):
        if search_user("_id", ObjectId(id)) == None:
            raise HTTPException(status_code=400, detail= "No se puede eliminar un usuario que no existe")
        client.users.find_one_and_delete({"_id":ObjectId(id)})

@router.get("/")
async def users(user:User):
    return users_schema(client.users.find())

@router.get("/{id}")
async def user(id:str):
    return search_user("_id",ObjectId(id))

@router.put("/", response_model=User)
async def user(user: User):

    user_dict = dict(user) 
    del user_dict["id"]

    try:
        client.users.find_one_and_replace(
            {"_id": ObjectId(user.id)}, user_dict)
    except:
        return {"error": "No se ha actualizado el usuario"}

    return search_user("_id", ObjectId(user.id))

def search_user(field:str, value):
    try:
        user = client.users.find_one({field:value})
        print(user)
        return User(**user_schema(user))
    except:
        "no se encuentra usuario"
        


