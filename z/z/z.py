import reflex as rx
from supabase import create_client, Client
import asyncio
import websockets
import json

SUPABASE_URL = "https://gcjyhrlcftbkeaiqlzlm.supabase.co"
SUPABASE_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdjanlocmxjZnRia2VhaXFsemxtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MTU3MjQ3NzAsImV4cCI6MjAzMTMwMDc3MH0.MFsm9DJ9XnVnsTUK-N2SsCBf8wnhW03mGp5d2Z2Jf9Q"

async def listen_changes(state):
    uri = f"wss://{SUPABASE_URL.replace('https://', '')}/realtime/v1/websocket?apikey={SUPABASE_KEY}"
    async with websockets.connect(uri) as websocket:
        await websocket.send(json.dumps({
            "event": "phx_join",
            "topic": "realtime:public:Horarios",
            "payload": {},
            "ref": 1
        }))
        while True:
            response = await websocket.recv()
            data = json.loads(response)
            print("Cambio recibido:", data)
            await state.update_data(data['new'])



class Supabase():
    horario = ""

    def __init__(self):
        self.client = create_client(SUPABASE_URL, SUPABASE_KEY)


    def unico_horario(self, id: int):
        cant = self.client.table('Horarios').select("*").execute()
        for i in cant.data:
            if i["id"] == id:
                return i["horario"]

    def data(self):
        response = self.client.table('Horarios').select("*").execute()
        return response.data

    def cant_users(self, id):
        cant = self.client.table('Horarios').select("*").execute()
        for i in cant.data:
            if i["id"] == id:
                return i["cant_users"]

    def check_cant_users(self, id):
        if self.cant_users(id) < 4:
            return True
        return False

    def reservar(self, id:int):
        cant = self.client.table('Horarios').select("*").execute()
        for i in cant.data:
            if i["id"] == id:
                contador = i["cant_users"]
                contador += 1
                if i["cant_users"] < 4:
                    actualizar = self.client.table('Horarios').update({'cant_users': contador}).eq('id', id).execute()
                else:
                    print("la clase está llena")
    
    def cancelar(self, id:int) -> rx.Component:
        cant = self.client.table('Horarios').select("*").execute()
        for i in cant.data:
            if i["id"] == id:
                contador = i["cant_users"]
                contador -= 1
                if i["cant_users"] >= 0:
                    actualizar = self.client.table('Horarios').update({'cant_users': contador}).eq('id', id).execute()
                
        

supabase = Supabase()

SUPABASE_URL = "https://gcjyhrlcftbkeaiqlzlm.supabase.co"
SUPABASE_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdjanlocmxjZnRia2VhaXFsemxtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MTU3MjQ3NzAsImV4cCI6MjAzMTMwMDc3MH0.MFsm9DJ9XnVnsTUK-N2SsCBf8wnhW03mGp5d2Z2Jf9Q"

client: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

class Reservacancela(rx.State):
    def __init__(self):
        self.horarios = supabase.data()
        
    async def reservar_turno(self, id: int) -> list:
        supabase.reservar(id)
        self.horarios = supabase.data()
    
    async def cancelar_turno(self, id: int):
        supabase.cancelar(id)
        self.horarios = supabase.data()
        
    def update_data(self, new_data):
        for i, horario in enumerate(self.horarios):
            if horario['id'] == new_data['id']:
                self.horarios[i] = new_data
                break
        else:
            self.horarios.append(new_data)
        self.update()

    
    

class Color:
    color_red: str = "red"
    color_green: str = "green"

color = Color()

@rx.page(title="turnos", description="Taller de cerámica")
def index() -> rx.Component:
    return rx.center(
        rx.vstack(
            button(1),
            button(2),
            button(3),
            button(4),
            button(5)
        )
    )

def button_green(text, click, id) -> rx.Component:
    return rx.button(
        rx.text(text),
        on_click=click,
        color_scheme=color.color_green
    )

def button_red(text, id) -> rx.Component:
    return rx.center(
        rx.button(
            rx.text(text),
            disabled=True,
        ),
        rx.button(
            rx.text("¿Cancelar esta clase?"),
            on_click=Reservacancela().cancelar_turno(id)
        ),
    rx.vstack(
            rx.text(
                "(Si no cancelas con un dia de anticipacion",
                size="1",
                spacing="0px",
                padding="0px",
                margin="0px"
            ),
        rx.text(
                "no podras recuperar la clase)",
                size="1",
                spacing="0px",
                padding="0px",
                margin="0px"
            )
        )
    )

def button(id):
    return rx.cond(supabase.check_cant_users(id),
                   button_green(f"Turno de las {supabase.unico_horario(id)}", Reservacancela.reservar_turno(id), id),
                   button_red(f"Turno de las {supabase.unico_horario(id)}", id)

                )  
    
app = rx.App()
                               