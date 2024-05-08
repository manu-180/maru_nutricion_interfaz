
lista_sueldos = {"ale":600000, "naza": 3000000, "ro":700000, "cami": 10}

def sueldo_aumento(sueldos, aumento):
    sueldos_resultado = {}
    for persona in sueldos:
        sueldo = int(sueldos.get(persona) + sueldos.get(persona)* (aumento/100))
        sueldos_resultado[persona] = sueldo
    return sueldos_resultado
    
lista_sueldos = sueldo_aumento(lista_sueldos,50)
print(lista_sueldos)

lista_sueldos = sueldo_aumento(lista_sueldos,12)
print(lista_sueldos)

def bono_para_los_que_no_cobran_nada_como_cami(sueldos):
    resultado = {}
    for i in sueldos:
        if sueldos.get(i) < 100:
            resultado[i] = sueldos.get(i) + 1000000
        resultado[i] = sueldos.get(i)
    return resultado
                
    
def clasificacion(sueldos):
    resultado = {}
    for i in sueldos :
        if lista_sueldos.get(i) > 1000000:
            resultado[f"el sueldo de {i}"] = "es un sueldazo"
        elif lista_sueldos.get(i) > 500000:
            resultado[f"el sueldo de {i}"] = "es un buen sueldo"
        else:
            resultado[f"el sueldo de {i}"] = "es un sueldo de mierda"
    return resultado

print(clasificacion(lista_sueldos))
print(bono_para_los_que_no_cobran_nada_como_cami(lista_sueldos))

