# DeltaFG23 (bloque 8, Claude, 10 dic 2026 tarde)
Base: DeltaFG22. Cadena desde FG20 (banco21/rebuild22.sh): aplicar_fg21 -> opt_lote1 -> opt_lote2_chatgpt -> aplicar_fg22
(incluye FG22b: OCUPA y GEOLUZ) -> opt_fg22_chatgpt -> opt_lppmuerto_chatgpt (solo normal). Proveedor: aplicar_fg21_proveedor
-> aplicar_fg22_proveedor.

## Recertificacion CPU/GPU con SM 6.6 (captura 32254, BIDIR.off, intermedios)
Banco CPU frente a la GPU: 96,92 % exacto, 99,53 % a <= 2 codigos, 0,10 % > 16 (antes 94-97 %): SM 6.6 no rompio la
coincidencia.

## 1. Transparencia de la parte delantera de la moto vista de lado (rueda delantera)
Causa (vista de huecos del video + captura 32254): la rueda GIRA. Su silueta no se mueve en la pantalla, pero los vectores
de su superficie son de rotacion (abajo como el suelo, arriba al reves). Al desplazar esos puntos en linea recta se abren
huecos DENTRO de la propia rueda; el relleno los toma del suelo (en el contacto, casi la misma profundidad): asfalto
dentro del neumatico. Pasa con BIDIR encendido y apagado.
Arreglo OCUPA (banco 2 bit 14, encendido): si P y C muestran en x el mismo objeto (misma profundidad en los dos instantes y
el mismo color) y la geometria es debil (hueco o sin donante valido; no P directo, no salidas por el borde: son de EXH) con
un donante claramente mas lejano, en t ese objeto ocupa x: se toma de x en P y en C. 32254: neumatico solido.
Probado lo contrario: la 1a version (tambien sin clave y sobre P directo) cambiaba 10 % de la imagen en las salidas por el
borde (sustituia a EXH) y pisaba la media luna de 23357 (P directo); corregido.

## 2. Parpadeo de la sombra con LPP apagado
Causa (diagnostico por pixel en la sombra bajo la rueda trasera de 32254): la sombra de la moto esta quieta en la pantalla
y el asfalto corre debajo; la geometria trae suelo de sitios iluminados y la sombra se tiene que volver a poner:
- GEOPLT (geoOnly) anulaba el reiluminado en el suelo DESPUES de la luz quieta comprobada (su comentario: "la luz la pone la
  sombra nueva" = LPP). Con LPP apagado nadie ponia la sombra: zona iluminada con los "dientes" de la sombra desplazados.
  Eso es lo que LPP "arreglaba" (a bloques). 41 % de la zona.
- La luz quieta usa lp (grande y difuminada): no ve sombras finas (franja bajo el neumatico, radios): dG < .06 en un 38 %.
Arreglo GEOLUZ (banco 2 bit 15, encendido): (a) geoOnly no anula una luz quieta comprobada (useS); (b) luz quieta fina:
medias locales 3x3 (paso 2 px) de la misma superficie en x (P y C) y en los donantes; si en x la luz es la misma en P y C,
los donantes tambien son coherentes, en x se ve la superficie del donante y la diferencia tiene COLOR DE SOMBRA (todo mas
oscuro y el azul baja menos que el rojo), la geometria se oscurece con la razon fina, con peso continuo (sin motas), y en esa
proporcion bajan el reiluminado grueso y la busqueda.
Probado lo contrario: sin la prueba de color, el paso de cebra de 24221 (rayas blancas repetidas: en x hay blanco en P y
en C) se tomaba por luz (5-6 % de la imagen); con peso todo/nada salian motas; aclarar (salir de la sombra) pintaba
parches en el contacto de 23357: solo oscurecer.
Resultado: 32254 sombra bajo la rueda recuperada (como P y C; sin los bloques de LPP). Pendiente: costura fina en el borde
superior de esa sombra y un parche pequeno en el contacto de la rueda trasera de 23357 (GEOLUZ.off lo quita).
Nota: en 32254 el interior de las sombras grandes ya era correcto (0,1645 frente a 0,164/0,163); el parpadeo era de las
zonas que el suelo cruza junto a la moto.

## Banco (8 rafagas, LPP y FRANJA apagados como en el juego)
FG23 frente a FG22: 0,08-0,60 % de pixeles > 16 codigos (OCUPA + GEOLUZ). Con OCUPA y GEOLUZ apagados = FG22 bit a bit.
BIDIR.off = FG20 bit a bit (8 rafagas). Optimizaciones de ChatGPT (FG22: 5 cambios de transporte + LPP muerto): identicas bit
a bit en las 8 rafagas y en 32254. Depuracion = normal (32254, 23357).

## Contraste con la auditoria de ChatGPT de FG22
- Coherente y aplicado: optimizaciones exactas (verificadas en el banco real, no solo sinteticas); no activar IDC/BORDEID
  (en el juego no mostraron efecto); medir con LPP y FRANJA apagados.
- Su prioridad (procedencia del color y cobertura) es correcta en general, pero NO explica los dos artefactos del juego: la
  transparencia es la rotacion de la rueda (huecos dentro de la silueta) y el parpadeo es GEOPLT dependiendo de LPP +
  resolucion de lp. Ninguno de sus casos sinteticos tiene objetos que giran ni sombras quietas sobre suelo que corre.
- "No mas heuristicas globales de profundidad": OCUPA es local (solo geometria debil, mismo color, no salidas) y GEOLUZ usa
  la prueba de color de sombra de SST. Ambas con interruptor.

## Pendiente
- Lote de optimizaciones de la 1a auditoria no hecho: A4, A7, S4, S6, O2, agrupar barreras (ClearOcc+ClearZ, SplatOcc+SplatZ).
- Sombra: costura en el borde de la zona corregida; KABS/ShEvid se podrian retirar si LPP queda apagado para siempre.
- Una captura en juego de FG23 con INTERMEDIOS.on en la escena de la rueda delantera (vista de lado) y otra donde la sombra
  parpadee, para cerrar los dos casos con datos de GPU.

## Revision de las auditorias ChatGPT (ampliacion FG22 + FG23), 10 dic 15:xx
- Lote de rendimiento (cache de source en selA empaquetada, FRANJA clear, SXD legado, SSTA, HOLESGEO OR temprano,
  evidence, ShEvid solo historia con LPP apagado, OCUPA/GEOLUZ P1-P4): pruebas/opt_auditoria/aplicar.sh.
  Identico bit a bit a FG23 en 8 rafagas + 32254; LPP.on identico (23357 24221 6003); BIDIR.off = FG20 (8, mascara LPP on).
  DXC cs_6_6/cs_6_0 y DLL compilan. Bit SOURCECACHE: options bit 11 (FON2(14u) es OCUPA). Sin medida GPU.
- Banco sintetico de sombras (referencia exacta): GEOLUZ(a) (geoOnly && !useS) ayuda poco en estrechas; GEOLUZ(b) fina
  mejora nucleo en giro/rayas pero empeora estrecha_fija (19.3->25.5) y el residuo temporal de rayas (+5%).
  LPP original sigue muy por delante en sombras estrechas moviles (nucleo 77/72 vs 121/142).
- Q1 (OCUPA pierde color por fl&4): cierto en codigo, 0.003 % de pixeles en 32254/23357/6003, 0 >16 codigos.
- Q2 (composeB devuelve peso a la sombra fina): cierto en codigo; vetoU con wF>0 cambia 0.011 % en 32254. No explica la costura.
- OCUPA elige 0.93 % de pixeles en 32254 (clase 5 de donR).
- GEOLUZ fina no respeta GAIN.off/RELIT.off (contrato de ablacion); SST.off apaga tambien SXDLUZ (FON(29)&&FON(23)).
