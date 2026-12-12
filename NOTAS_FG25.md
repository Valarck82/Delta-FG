# DeltaFG25: bloque 1 (neutral) + bloque 2 (calidad, con interruptores)

Base: DeltaFG24 (protegida). Cambios de fuentes: FG25_desde_FG24.patch. Plan acordado con ChatGPT (10 dic).

## Dominio de color (medido, pruebas/banco24/dominio.py)
23908, la misma sombra sobre pintura amarilla y asfalto, razon sombra/luz por canal:
- PQ: descartado (diferencia entre materiales ~1 en log). Lineal sRGB: peor que el codificado (0,11-0,19).
- Codificado con log(I + 0,03): el mas coherente (diferencia media 0,068-0,082; sin el 0,03: 0,091-0,110).
- Lo que no se traslada: el tinte. Sobre pintura la sombra es casi neutra, sobre asfalto azulada (~0,2 en el azul).

## Bloque 1 (neutral, bit a bit igual que FG24)
- INVENTARIO_FG24.md: escritores y consumidores de og, relit, o15, rec, donR, col, result, lppC/D.
- pruebas/instrumentar.py: copia instrumentada (shader y replay) con la ruta que deja el color final de cada pixel y el
  peso optico efectivo alfa = (1-U) STEX A + U inner antes de HOLES/fl&4/HUD. Salida identica a FG24 (9 rafagas, banco).
- Reorganizacion: LUZ24 se decide antes de GEOLUZ fina (que no corre donde manda LUZ24; su efecto se anulaba) y el
  desempate de candidatos solo se calcula si puede usarse (sig && shp24).
- Certificado frente a FG24: configuracion del juego (9), de la captura (8), LUZ24.off+HUD24.off = FG23d (8),
  BIDIR.off = FG20 (8), LPP.on (3), reset (2), basura en buferes (2), depuracion = normal (3), banco (12 imagenes),
  fases t = 0,25 / 0,5 / 0,75 (4x simulado en el banco). Falta: captura real a 4x y ejecutar SM 6.0 (solo compila).

## Instrumentacion en las rafagas reales (FG24)
Ruta final: mezcla 88-90 %, HUD24 ~9,7 %, huecos 0,1-1,3 %, fl&4 0,2-1,5 %. LUZ24 actua en el 2,4-14,8 %.
LUZ24 dentro de hueco: 6-622 px (casi siempre gana el hueco). C1 (vetoO, fuera de LUZ24, U*inner > 0): 2.400-21.000 px.
GEOPLT con peso recuperado por el suavizado: 7.000-38.000 px (previsto). GEOLUZ fina: 750-12.000 px.

## Bloque 2 (calidad; banco de 8 escenas: recta, curva, rejilla, inclinada + penumbra ancha, sombra de poste que va con
## el suelo, moto lenta y modelo de sombra medido en NTE). Tabla por escena: BANCO24_FG25_por_escena.txt
| cambio | de serie | resultado (media de 8 escenas) |
|---|---|---|
| LUZSUAVE: candidatos ponderados e^(-(s-mejor)/0,05), los mismos pesos para a y b (a-b = q se conserva antes del recorte) | si (LUZSUAVE.off) | borde 46,4 -> 44,6 (mejor en las 8), temporal 13,25 -> 13,00 (mejor en las 8), nucleo 13,06 -> 12,91; malos % 7,42 -> 7,21 (peor en rejilla +0,22 y modelo NTE +0,27) |
| C1: con veto optico, inner tampoco recupera peso de los vecinos (limite al valor local, no a cero) | si (C1.off) | banco sin cambio; rafagas 0,15-0,44 % de pixeles, invisible. Correccion de contrato; no limita alfa (U puede subir) |
| LUZEXACTA: reconstruccion (g + 0,03) e^a - 0,03 | NO (LUZEXACTA.on) | nucleo -14 %, luz cercana -16 %, temporal -10 %, pero borde +8,7 % y malos % +5 %, peor en las 8 escenas: el sesgo antiguo tapaba una sobrecorreccion en el borde que se mueve |
| GEOLUZ.off con LUZ24 (ablacion, no cambio) | - | practicamente igual (nucleo 12,91 -> 12,93): en el banco GEOLUZ casi no aporta donde hay LUZ24. Sin separar parte a y fina (mismo interruptor) |

FG25 de serie frente a FG24 en las rafagas: 0,4-2,9 % de pixeles distintos, 0,04-0,41 % > 16 codigos; sin regresion
visible en las ventanas de mas cambio (24229, 6003, 32254).

## Combinaciones de interruptores
- FG24 exacta: C1.off + LUZSUAVE.off (LUZEXACTA apagada de serie).
- FG23d exacta: ademas LUZ24.off + HUD24.off.
- FG20 exacta: BIDIR.off (con LPP.on, como FG20).

## Pendiente (para el debate)
- Separar el error de estimar d del de aplicarlo (d de referencia del generador), antes de volver a la inversa exacta.
- Borde de la sombra que se mueve (la causa probable de la perdida de LUZEXACTA y del error en "inclinada").
- Tinte: transferir solo el brillo (m = dot(d, LUMW)) cuando la medida y el donante son de material distinto; probar
  en una rafaga distinta de 23908.
- LUZ24 en huecos: medir cuantos donantes son validos antes de decidir la autoridad.
- Coste GPU de LUZ24 y de composeA; captura real a 4x; ejecutar la ruta SM 6.0.
