def user_schema(user):
    return {"id": str(user["_id"]),
            "name": user["name"],
            "email":user["email"]}
    
def users_schema(users):
    return [user_schema(i) for i in users]
