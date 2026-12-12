# DeltaFG24: sombra (LUZ24) y velocimetro (HUD24)

Base: DeltaFG23d. Cambios completos: FG24_desde_FG23d.patch (src). Interruptores nuevos (flags bits 1 y 2, sin gastar
los 48): LUZ24.off y HUD24.off. Con los dos apagados la imagen es la de FG23d bit a bit (9 rafagas); con BIDIR.off, la
de FG20 (8 rafagas). Depuracion = normal (23357, 24229, 32254).

## Diagnostico (videos 170039, 165906 y 170206 del 10 dic)
- En las imagenes generadas la sombra de la moto sale con trozos claros junto a la rueda, las partes finas (manillar,
  brazo) rotas y manchas de sombra fantasma: la luz se estimaba con mapas gruesos (lp, 1/8) y cada donante geometrico
  trae la luz del sitio de donde viene (el suelo resbala bajo una sombra que va con la pantalla).
- Banco nuevo con verdad exacta (pruebas/banco24): moto vista desde atras, asfalto en perspectiva que avanza, sombra
  pegada a la moto con partes finas, rayas y rejilla amarilla; 4 escenas (recta, curva, rejilla, inclinada). FG23d
  reproduce los mismos defectos que el video (vista en comparaciones/banco_*).
- El velocimetro: el HUD se copiaba de C si se distinguia del fondo limpio en C. Bajo el panel semitransparente el
  fondo era el de C (las rayas cortadas en el borde del panel: el "duplicado") y donde el texto blanco coincidia con
  una raya blanca en C el texto se perdia.

## LUZ24 (composeA)
La luz se mide con razones de la MISMA porcion de suelo en P y en C (el color del suelo se anula), a resolucion
completa: q = luz(c) - luz(p) (los dos donantes), d1 = luz(x) - luz(aguas arriba) (lo que hay en x en C frente a P),
d2 = luz(x) - luz(aguas abajo) (lo que hay en x en P frente a C). Con la sombra quieta en pantalla salen candidatos
exactos (a = luz(x)-luz(p), b = luz(x)-luz(c)): por d1, por d2, "x como p" y "x como c"; se elige el que mejor
explica el aspecto de P y C en x (media 3x3; solo desempata, no da el valor). Razones en media de 5 tomas, zona
muerta continua (0,10-0,25) y solo con forma de sombra de NTE (tres canales en el mismo sentido y el tinte azul medido
en 24229/23908/32254). Solo en el suelo (plano) que resbala (> 3 px) y con algun cambio de luz; si no, la ruta de
siempre. Donde se aplica: og = relit = la luz nueva y sin optica ni suavizado que la deshagan (vetoU, vetoO, fl&4,
inc y SXD fuera).

## HUD24
- HUD si se ve en C o en P (el HUD esta quieto).
- El pixel del HUD sigue por la ruta completa (fondo de t) y composeB pone encima el HUD de C con su transparencia:
  o = fondo*k + h, k = (oC-oP).(bC-bP)/|bC-bP|^2; out = oC + k*(fondo_t - bC). k = 0 si el HUD cambia (otra cifra) o el
  fondo no cambia (entonces es la imagen real, como antes). k va en donR (bit 6 y bits 8-15).

## Banco24 (error frente a la verdad, codigos de 10 bits; menos es mejor)
| escena | nucleo FG23d -> FG24 | borde | luz cerca | malos % (>40) | temporal |
|---|---|---|---|---|---|
| recta | 18,2 -> 7,8 | 45,9 -> 32,6 | 30,1 -> 20,2 | 12,7 -> 3,3 | 16,0 -> 8,7 |
| curva | 20,3 -> 13,5 | 52,7 -> 49,7 | 35,7 -> 30,1 | 13,4 -> 6,2 | 18,0 -> 13,2 |
| rejilla | 22,4 -> 14,1 | 79,7 -> 56,9 | 39,2 -> 29,6 | 17,7 -> 8,2 | 20,4 -> 14,3 |
| inclinada | 40,8 -> 29,3 | 91,1 -> 91,7 | 64,8 -> 58,7 | 25,2 -> 18,0 | 34,1 -> 27,5 |
LPP.on en el mismo banco: igual que FG23d (no aporta aqui).

## Rafagas reales (configuracion del juego: SXD encendido, LPP y FRANJA apagados)
Cambian 3,7-7,9 % de los pixeles (>16 codigos). Visto: 32254 sin la mancha fantasma bajo la sombra; 24229 sombra del
piloto entera (FG23d tenia trozos claros); 23994 sin el bloque blanco de la cebra dentro del panel del velocimetro;
23357 sin regresion visible. Quedan: hueco claro junto a la rueda de 24229 algo mas oscuro en su borde izquierdo;
alguna mota en la pintura blanca; los petalos (6003) igual de mal que antes.

## Limites conocidos
- Sombra que se mueve rapido sobre el suelo (moto inclinandose, escena "inclinada", 23908): mejora poco (supone sombra
  quieta en pantalla).
- Franja inferior de la pantalla (suelo que sale por abajo): relleno con sombras fantasma (heredado, no tocado).
- HUD24 en giros muy fuertes muestra bajo el panel el fondo interpolado, tan bueno o malo como alrededor.
- Sin medida GPU: LUZ24 anade unas 40 lecturas por pixel de suelo con cambio de luz.
