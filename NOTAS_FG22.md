# DeltaFG22 (bloque 7, Claude, 10 dic 2026, trabajo nocturno 8:00)
Base: DeltaFG21b. Se genera desde FG20 con: aplicar_fg21.py -> aplicar_opt_lote1.py -> aplicar_opt_lote2_chatgpt.py ->
aplicar_fg22.py (shaders) y aplicar_fg21_proveedor.py -> aplicar_fg22_proveedor.py (proveedor). banco21/rebuild22.sh.

## Verificado en el banco CPU (8 rafagas: 23357 23908 24221 23966 23994 6003 15591 24229)
- Lote 2 de ChatGPT (7 cambios exactos): BIDIR on = FG21b bit a bit; BIDIR.off = FG20 bit a bit.
- FG22 con los 5 interruptores nuevos apagados = FG21b + lote 2 bit a bit; BIDIR.off = FG20 bit a bit.
- FG22 por defecto frente a FG21b (todo encendido): 0,11-0,80 % de pixeles distintos, 0,04-0,43 % > 16 codigos; casi
  todo es LPP apagado. Frente a FG21b con LPP.off: 0,01-0,09 % > 16 codigos (lo nuevo es pequeno).

## LPP (hallazgo del juego): CONFIRMADO en el banco -> apagado por defecto
- 23908 (sombra de la moto sobre la raya amarilla) y 23994 (sombra del piloto en la acera): con LPP aparecen bloques de
  bordes duros, venas claras y fragmentos oscuros sobre la sombra (comparaciones/23908_sombra_LPP.png, 23994_...). Con
  LPP apagado desaparecen (la sombra queda mas suave). LPP cambia 0,02-0,34 % de la imagen pero siempre a lo grande:
  shMin sustituye el pixel entero.
- Causas que ChatGPT senala (contrastadas en el codigo, todas reales): shMin acepta por la MAGNITUD media 5x5 de
  |lc - composicion| (ni signo ni identidad); AGREE acepta un estado copiado del otro instante (kP=1, kC=-1 -> 1,1);
  las mascaras son de 1/4 de resolucion (shQ*/shF/shZ) y rellenadas (ShFill): de ahi los bloques rectangulares.
- FG22: LPP apagado por defecto; DeltaFG_interruptores\LPP.on lo enciende. Con LPP apagado (sin depuracion ni
  intermedios) no se lanzan ShQuad, ShBlurH/V, ShNear0/1, ShFill ni ShMin (tampoco ShMin con transfer = 0). Se quedan
  ShClear (plano del suelo: GEOPLT y FRANJA) y ShEvid (historia de KABS, por si se vuelve a encender en caliente).
- Pendiente (si se quiere recuperar LPP): aceptar en shMin por el cambio CON SIGNO y con forma de sombra, AGREE solo con
  dos observaciones (no copias), mascaras a mas resolucion o con bordes por identidad, y respetar donR.

## Correcciones de identidad (banco 2, bits 9..13) y decision
| Bit | Nombre | Auditoria | Resultado en el banco | Por defecto |
|---|---|---|---|---|
| 9 | IDHUECO | Q1 PHUECO bloquea P delante | 0,00x %: correcto y casi nunca actua | encendido |
| 10 | IDC | Q2 OR de okC, P de got por occ, F (EXH->generico) | 1,5-1,9 % > 16: vallas de 23357 MAS rotas (el OR protegia el fondo que se ve entre barrotes) | APAGADO (IDC.on) |
| 11 | VALOPT | C/Q4 registro valido + veto optico en COMPB2 | 0,02-0,05 %: correcto | encendido |
| 12 | BORDEID | Q5 bilineal por identidad en bordes | 0,4-0,6 %: menos mezcla pero barrotes mas dentados | APAGADO (BORDEID.on) |
| 13 | COVP | Q7 cobertura con profundidad de P | 1a version (solo P): rompia la furgoneta (lee la profundidad del oclusor); 2a (banda de identidad + profundidad de P del mismo instante): 0,02-0,03 %, furgoneta intacta | encendido |
IDC y BORDEID quedan para probar en el juego (.on); en CPU no son mejores. Probar lo contrario hecho en ambos.

## Proveedor y robustez
- Indice de 23 bits (R1): transportP no actua si la rejilla pasa de 2^23 celdas (4096x2160 nativo): BIDIR sin P.
- Estado por instancia (R2): kcode y SM 6.6 son miembros de Feature. Los intervalos de fotograma siguen siendo globales
  (un solo bucle de presentacion; documentado).
- kcode (R3): options bit 15 = la razon viene del proveedor (un 0 es "no transportar"); el replay solo inventa FG_KCODE
  si el bit 15 es 0 (capturas antiguas).
- donR (R4): se borra siempre al empezar composeA (tambien con BIDIR.off); los bypass quedan sin bit de validez.
- Tiempos: lineas nuevas "gpuMs separado" y "media separada": splatZ (clearZ+splatZ), splatV (con el transporte de P),
  composeB_solo y shMin. Las etiquetas antiguas no cambian.
- FRANJA.off ya creado en DeltaFG_interruptores (prueba comparable, como pide ChatGPT); LPP.on, IDC.on y BORDEID.on en
  Interruptores_disponibles.

## Respuestas a las preguntas de ChatGPT (resumen)
- Polaridad de LPP: en el banco, LPP encendido = fragmentos; apagado = limpio (coincide con el juego). Con FG22 el log
  dice "apagadas: ... LPP" por defecto (mascara con 0x800).
- PHUECO: solo veta si P no es claramente mas cercano (IDHUECO). 23357/23966: sin cambio visible.
- got vs muestra valida: IDC lo implementa pero empeora estructuras finas; la identidad por extremos necesita una prueba
  que no sea la banda de profundidad (pendiente: coherencia de trayectoria del vecino).
- Segundo candidato de ownP (Q3) y PACEL con perspectiva (Q8), intervalo de profundidad (Q9): no hechos (diseno; no se
  anaden umbrales sin datos). Veto por componente hasta result (Q4): hecho para U y A en COMPB2; SXDLUZ/FRANJA/LPP no
  (LPP apagado). OKMV2/PROPC (Q10): documentado que la validacion de destino de P directo no depende de OKMV2.
- Waves: AUTO (sin [WaveSize]). W1 no aplicado (el banco CPU no emula operaciones de wave).
- SM 6.0 de respaldo: compila con DXC 1.8 (FG21_I64=0); no certificado en GPU.

## Medir en el juego
1. FG22 tal cual (LPP apagado, FRANJA.off): sombra de la moto, rayas, furgoneta, vallas; tiempos (lineas separadas).
2. A/B rapido: LPP.on, IDC.on, BORDEID.on (uno a uno). 3. BIDIR.off = FG20 para recertificar CPU/GPU con una captura.
