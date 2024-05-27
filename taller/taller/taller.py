import reflex as rx
import os
from supabase import create_client, Client

# "#F1F2F4"
BASE_STYLE = {
    "font_family": "Poppins",
    "font_weight": "300"}


SUPABASE_URL = "https://gcjyhrlcftbkeaiqlzlm.supabase.co"
SUPABASE_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdjanlocmxjZnRia2VhaXFsemxtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MTU3MjQ3NzAsImV4cCI6MjAzMTMwMDc3MH0.MFsm9DJ9XnVnsTUK-N2SsCBf8wnhW03mGp5d2Z2Jf9Q"

client: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

class State(rx.State):
    email_width = "0px"
    email = "Inserte su email"
    email_value= ""
    email_underline= "0px solid white"
    
    email_check_opacity = "0%"
    email_status = False
    email_check_pos = "translate(5px, 0px)"
   
    password_width = "0px"
    password = "Inserte su contraseña"
    password_value= ""
    password_underline= "0px solid white"
    
    password_check_opacity = "0%"
    password_status = False
    password_check_pos = "translate(5px, 0px)"    
    
    box_width="60px"
    box_height="60px"
    
    result_sign_in = ""
    result_pos = "transform(0px, 0px)"
    result_opacity="0%"
    result_color=""
    
    def open_box(self):
        self.box_width = "350px"
        self.email_width = "300px"
        self.email_underline = "2px solid white"
        
        if self.email_status:
            self.email_underline = "2px solid green"

        
        
    def on_check_email(self, email_value):
        self.email_value = email_value
        if any(
            domain in self.email_value
            for domain in ("@gmail.com", "@hotmail.com","@aol.com")            
        ):
            self.email_underline = "2px solid green"
            self.box_height = "110px"
        self.password_width ="300px"
        self.password_underline = "2px solid white"
        self.email_check_pos = "transform(-250px, 0)"
        self.email_check_opacity = "100%"
        self.email_status = True
    
    def on_check_password(self,password_value):
        self.password_value = password_value
        if len(self.password_value) >= 8:
            self.box_height = "250px"
            self.password_underline = "2px solid green"
            self.password_check_pos = "transform(-250px, 0px)"
            self.password_check_opacity = "100%"
            self.password_status = True    
    
    def user_sign_in(self):
        pass   
        
def input_field(input_width, text_value, holder, func_change, _type):
    return rx.input(
        width=input_width,
        value=text_value,
        transition="width 0.5s ease 0.65s",
        placeholder=holder,
        color="#F1F2F4",
        border="None",
        font_size="13px",
        letter_spacing="0.5px",
        focus_border_color="None",
        type=_type,
        on_change=func_change,

    )
    
def input_box():
    return rx.container(
        rx.vstack(
            rx.spacer(),
            rx.hstack(
                rx.container(
                    input_field(
                        State.email_width,
                        State.email_value,
                        State.email,
                        State.on_check_email(),
                        "text", 
                        ),
                    padding="0px",
                    width=State.email_width,
                    border_bottom=State.email_underline,
                    transition="width 0.65 ease 0.65s",     
                ),
                rx.checkbox(
                    color_scheme="green",
                    opacity=State.email_check_opacity,
                    is_checked= State.email_status,
                    transform=State.email_check_pos,
                    transition="opacity 0.8s, transform 0.65s ease",
                )
                ),
            rx.spacer(),
            
        ),
        rx.container(
                    input_field(
                        State.password_width,
                        State.password_value,
                        State.password,
                        State.on_check_password(),
                        "password", 
                        ),
                    padding="0px",
                    width=State.password_width,
                    border_bottom=State.password_underline,
                    transition="width 0.65 ease 0.65s",     
                ),
                rx.checkbox(
                    color_scheme="green",
                    opacity=State.password_check_opacity,
                    is_checked= State.password_status,
                    transform=State.password_check_pos,
                    transition="opacity 0.8s, transform 0.65s ease",
                ),
            rx.spacer(),
            rx.container(
                rx.button(
                    "inisiar sesion",
                    width="250px",
                    height="45px",
                    color_scheme="blue",
                    on_double_click=State.user_sign_in()
                ),
                min_width="50px",
                height= "50px",
                justift_content="center",
                center_content=True,
                ),
        width=State.box_width,
        height=State.box_height,
        bg="#1D2330",
        border_radius="5px",
        padding="8px",
        display="grid",
        position="relative",
        overflow="hidden",
        transition="width 0.65s, heigth 0.65s cubic-bezeir (0.175, 0.885, 0.32, 1.275)",
        on_click= State.open_box(),
        )
    
def index():
    return rx.container(
        rx.vstack(
            input_box(),
            rx.container(
                rx.text(
                    State.result_sign_in,
                    transform=State.result_pos,
                    opacity=State.result_opacity,
                    color=State.result_color,
                    font_size="20px",
                    font_weight="bold",
                    transition="opacity 0.55, transform 0.55 ease"),
                min_width="60px",
                height="60px",
                display="grid",
                place_items="center",
            )
        ),
        height="100vh",
        display="grid",
        position="relative",
        overflow="hidden",
        place_items="center",
    )




app = rx.App(
    style=BASE_STYLE,)
app.add_page(index)
