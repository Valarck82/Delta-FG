# DeltaNova01 — notas

Idea: cada pixel del fotograma inventado tiene dos fuentes de verdad.
- Geometria del juego (profundidad + movimiento, con perspectiva, re-anclaje, ocupacion de P, distancia en el instante t):
  QUE superficie va en cada sitio y su textura (rayas, rejillas, chevrones, petalos, barrotes, edificios, cabezas).
- Busqueda en la imagen tipo Lossless, ahora a media resolucion (mas barata): lo que se mueve distinto (sombras,
  reflejos, ruedas que giran).
- La busqueda solo manda en ZONAS cuyo contenido no va pegado a la superficie. Prueba de dos hipotesis en cada lectura
  de la busqueda (de donde viene en P lo que se ve en C: del sitio del juego o del de la busqueda); solo cuentan los
  sitios donde predicen cosas distintas; se suman por zona del mismo vector a 1/8 de pantalla.
- Zona no pegada: textura de la geometria + luz de la busqueda (sombra que llega o se va). Hueco de la geometria con
  la busqueda comprobada en las dos imagenes: la busqueda (rueda que gira).

Banco (verdad a 2 imagenes de distancia = 30 fps base; shader emulado en CPU, error medio / % pixeles malos):
  caso      LS24            DeltaNova01 (banco)
  m43_1     0.0378/8.47     0.0318/6.77   (emulado 0.0316/6.73)
  m43_3     0.0449/10.09    0.0431/10.10
  moto_1    0.0187/2.02     0.0186/2.21
  moto_3    0.0402/8.81     0.0393/8.72
  por_1     0.0548/14.49    0.0534/14.41
  por_3     0.0440/10.40    0.0418/10.51
  c30_2     0.0540/15.63    0.0477/12.87
  bar_3     0.1510/40.97    0.1280/36.95
  daf_3     0.1282/40.16    0.1215/39.12
  c60_2     0.0441/9.07     0.0389/8.45
  4x (t=0.25, m43_1): emulado 0.0494/13.06 (rueda entera; queda algo de mancha en rayas junto a la moto).
Lo que NO ayudo (no repetir): reparar el vector de la rueda con el vecino verificado (REPAIR), comprobar P con su
propio movimiento (OKMV: rechaza 30 % por la perspectiva), huecos solo con la piramide (HOLEM=0, mezclado),
quitar SEL (en barrotes empeora mucho), comparar textura/luz pixel a pixel sin zonas.
Ojo: el banco compone el movimiento de 2 imagenes; se arreglo la composicion en zonas tapadas (verdad.py COMP_OCC).
Sin dxc aqui: comprobado con un simulador de HLSL en C++ (sintaxis/tipos) y ejecutando el shader en CPU sobre el banco.
Necesita GPU con binding tier 3 (92 UAV en la tabla; AMD/NVIDIA modernas lo tienen) y lectura tipada R32.
