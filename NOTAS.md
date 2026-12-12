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
