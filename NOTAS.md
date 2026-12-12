# DeltaNova04 — notas

Base: DeltaNova03. Cambios:
1. Huecos claros dentro de la sombra de la moto cuando gira (la sombra se mueve y cambia de forma en pantalla; la prueba
   de luz quieta fallaba en las fuentes del juego y quedaba el suelo iluminado). Ahora, si en el pixel P y C tienen la
   misma luz, la busqueda comprobada dice lo mismo, y el cambio respecto a las muestras del juego tiene el color de una
   sombra (todo mas oscuro y mas azulado; o al reves al salir de ella), es sombra. Raya blanca (gris) o amarilla (el azul
   no baja) no lo cumplen. Sin exigir lo de la busqueda empeoraba en barrotes (sombras periodicas); asi es neutro en el
   banco y limpia la rafaga 620 (2x y 4x).
   Probado y no adoptado: luz que se mueve con el vector de la busqueda (no arregla y empeora c60).
2. Captura con la tecla 9 (antes solo con el archivo). Despues de la primera, empieza en la imagen siguiente.
Pendiente: sombra sobre superficies pintadas (carril rojo, zona amarilla, letras y flechas blancas): se rompe y rasga
las marcas (video del usuario). Hace falta su rafaga.

# DeltaNova03 — notas

Base: DeltaNova02 (el usuario la vio como la que menos problemas ha dado). Le quedaba un "garbling" alrededor de la
sombra de la moto (rafaga DeltaLS_rafaga_620, render a 1129x636, moto girando: la sombra no esta quieta en pantalla).
Causa: en el borde nitido de la sombra la prueba "la busqueda coincide consigo misma" se hacia con la luz en grande
(borrosa); las dos lecturas de la busqueda estan en el mismo sitio de la sombra pero su luz en grande difiere, la
prueba fallaba en una franja de 2-3 px y alli quedaba la geometria (suelo iluminado): un aro claro dentro del borde.
Cambios:
1. La busqueda tambien vale si coincide consigo misma a resolucion completa (lo contrario, exigir las dos cosas, era
   peor). Quita el aro claro del borde de la sombra.
2. Donde las dos muestras del juego no son lo mismo (rueda que gira y se mueve en pantalla) y la busqueda se comprueba
   a resolucion completa en las dos imagenes, la busqueda (menos manchas bajo la rueda).
Banco 2x (simulador, % pixeles con error > 0.1): m43_1 6.21->6.15, m43_3 9.89->9.77, moto_1 2.31->2.12,
moto_3 8.59->8.27, por_1 14.18->13.99, por_3 10.72->10.44, c30_2 12.56->12.57, bar_3 36.00->36.09,
daf_3 38.67->38.17, c60_2 7.66->7.68. Mejor que LS24 en todos salvo moto_1 (2.02) y por_3 (10.40), casi iguales.
4x (t=0.25 y 0.75) en las dos rafagas del usuario: mas limpia que 02 (sin aro en la sombra, menos manchas en la rueda).
Probado y NO adoptado: suavizar a lo quieto en el borde de la sombra (neutro), no quitar la re-iluminacion donde la
luz quieta en el pixel difiere de la del juego (peor en c60), luz quieta con solo una de las dos fuentes (mucho peor),
quitar la busqueda en huecos de lo que sale por abajo (peor en el banco: el relleno de P no sigue la aceleracion).
Queda: algun trozo claro bajo la rueda cuando la moto se mueve en pantalla y pasa por encima de su propia sombra.

# DeltaNova02 — notas

Base: DeltaNova01 (geometria del juego para la textura + busqueda tipo Lossless a media resolucion; la busqueda y su luz
solo mandan en zonas no pegadas a la superficie). Probada por el usuario a 30 fps x2 en NTE: "pixel mess" en rayas de la
carretera y algo de duplicado. Su rafaga (DeltaLS_rafaga_2287) se reproduce igual con el shader ejecutado en CPU: era el
diseno, no la GPU. Esa rafaga es la prueba de esta version.

Cambios (todos medidos; "lo contrario" probado cuando algo salia peor):
1. Luz quieta en pantalla (sombra de la moto) comprobada en TRES sitios: en el pixel y en los sitios de las dos muestras
   del juego, P y C tienen la misma luz en el mismo sitio de la pantalla. Una raya pintada que se mueve con el suelo no lo
   cumple en sus fuentes (antes oscurecia rayas). Vale tambien con una sola muestra del juego. Si la diferencia de luz es
   fuerte, manda aunque la zona parezca pegada (quita la sombra fantasma y las manchas claras dentro de la sombra).
   Lo contrario (dejar la geometria ahi) era claramente peor.
2. Donde la geometria lo explica todo (dos muestras, misma textura, misma luz) no se re-ilumina con la busqueda.
   Lo contrario (re-iluminar del todo ahi) empeora en todos los casos.
3. Un hueco de la geometria solo pasa a la busqueda si la zona no va pegada (raya que sale por abajo de la pantalla:
   la busqueda encajaba asfalto con asfalto y la borraba). Lo contrario empeora.
4. Lo que sale (o entra) por el borde y la otra imagen no puede tener: no se re-ilumina con una busqueda sin comprobar.
5. Silueta quieta: si las dos muestras del juego no son lo mismo (una tapada sin que la profundidad lo vea: el suelo bajo
   la rueda trasera esta a la misma distancia que la rueda) y en el pixel P y C muestran lo mismo, se usa lo quieto
   (la raya ya no se pinta encima de la rueda).

Banco 2x (verdad a 2 imagenes = 30 fps base; shader ejecutado en CPU; % pixeles con error > 0.1):
  caso      LS24     DeltaNova01   DeltaNova02
  m43_1     8.47     6.73          6.21
  m43_3     10.09    10.10         9.89
  moto_1    2.02     2.21          2.31
  moto_3    8.81     8.72          8.59
  por_1     14.49    14.41         14.18
  por_3     10.40    10.51         10.72
  c30_2     15.63    12.87         12.56   (NTE en moto)
  bar_3     40.97    36.95         36.00
  daf_3     40.16    39.12         38.67
  c60_2     9.07     8.45          7.66    (NTE en moto)
4x (t=0.25 y 0.75) en la rafaga del usuario: mas limpio que 02-previa en rueda, raya y borde de la sombra.

Probado y NO adoptado (no repetir):
- Luz de la busqueda solo cuando sus dos lecturas valen (mezclado: mejor en barrotes, peor en Porsche/m43).
- Quitar del todo la luz de la busqueda (solo la luz quieta): mucho peor en moto y Porsche.
- Confianza solo con campo de la busqueda coherente: neutro, y no arregla la raya de abajo.
- Quitar las pruebas donde la luz es quieta en los dos sitios de la hipotesis del juego (y lo contrario): mezclado.
- "Algo mas cercano en P y C en ese pixel tapa tambien en t": en el suelo bajo la rueda la profundidad es la misma,
  no sirve; con color quieto no se activa nunca.
Queda: lineas finas de sombra que se mueven distinto que el suelo (salen a trozos), pequenas manchas en rayas que
salen por abajo de la pantalla con mucho movimiento, algo de borde irregular a la izquierda de la sombra.
Coste: igual que 01 mas ~2 lecturas por pixel en el pase A y la silueta en el pase B (solo donde hace falta).
Sin dxc aqui: comprobado con el simulador de HLSL en C++ (sintaxis/tipos) y ejecutando el shader en CPU.
