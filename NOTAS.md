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

## 05 (en pruebas) — parte de abajo de la pantalla
- Causa: con la moto el suelo de abajo se mueve 150-230 px por imagen. La franja de abajo del fotograma inventado es
  suelo que en C ya salio por abajo (hueco). El relleno lo buscaba en P con el movimiento propio de P (velocidad
  constante) -> se queda corto (el suelo que se acerca acelera) -> salto de 40-50 px, raya horizontal y sombra rota.
- EXH_ON (geoResolve): desde el pixel del hueco se camina en la direccion de su vector hasta la primera celda valida x0
  (pasos de 8 px y afinado a 1 px); si el punto de C de x0 sale por el borde, se prolonga su desplazamiento a P con el
  de x1 (48 px mas alla; con 8 px la pendiente sale ruidosa y las rayas torcidas). Prueba: el movimiento propio de P en ese sitio va en la direccion del suelo (0.3-3 veces); la
  rueda que lo tapa en P no se mueve -> se descarta. Banco con verdad (rafagas 6186/6441/5992, imagen n-1 y n+1 contra
  la n). Con 48 px y re-anclando los dos vecinos con el movimiento del juego interpolado (EXH_RA), simulador del shader,
  error medio en toda la imagen (sin 40 px de borde) / franja de abajo (260 filas), sin -> con:
    s41_3 (carril rojo) .0618/.0872 -> .0586/.0492    s86_3 (carril bus)   .0655/.0828 -> .0619/.0751
    am_3 (cuadricula)   .0531/.1419 -> .0426/.1117    c60_2 (moto)         .0371/.1091 -> .0368/.1049
    r60_3 (60 fps rojo) .0266/.0313 -> .0264/.0302    y60_3 (60 fps amar.) .0528/.1196 -> .0510/.1031
    m43_3 .0417 -> .0416   por_3 .0429 -> .0412   c30_2 .0470 -> .0468   nn_2 = .0243
  Algo peor: moto_3 .0383 -> .0384, por_1 .0529 -> .0532, daf_3 .1208 -> .1234 (giro de camara de 460 px, sale por
  la izquierda; la franja de abajo mejora). Con 8 px de separacion (primera version) r60 salia algo peor.
- Probado y NO adoptado: luz quieta en esos huecos (EXS: rayas blancas fantasma de la pintura), lo contrario (geometria
  pura: igual), prolongar sin la pendiente (peor), P no vale si no se mueve como el punto (OKMV2: algo peor; lo
  contrario: peor), campo de luz de Jacobi (mucho peor y caro), rellenar la razon de luz en la pintura (neutro).

## 06
- MENU_ON: si la imagen con HUD no coincide con la limpia en casi ningun punto de prueba (<=1 de 8), solo la busqueda.
  Sin comprobar con verdad (la rafaga del menu no guardaba la imagen que se ve): la captura ahora la guarda (real_hud).
- EXW_ON: en los pixeles que salen por el borde de C, la busqueda manda dentro de la zona (singleTerm=1). Era lo
  contrario de "que mande la muestra de P" (algo peor). Simulador con verdad: mejor en 8 de 14 (y60_3 .0510->.0499,
  c60_2 .0368->.0367, moto_3, por_3, nn_2, m43_1), algo peor en 5 (am_3 .0426->.0432, s86_3, y60_2, y60_4, r60_3).
- Probado y NO adoptado: la busqueda no sustituye la muestra en los huecos (HSRC) ni con una sola muestra (SRCS
  apagado): peor; lo contrario: igual. Saltar en la busqueda del vecino las celdas con otro movimiento (la rueda): peor.
  Geometria pura en lo que sale por el borde: peor. Pixel quieto del mismo material (SMAT): peor. Forma de sombra en la
  luz quieta (SSTQ): igual. SST2 con "o" en vez de "y" en las fuentes: peor. SSTD .25/.5: igual.
- Visto (6148, 45 grados por imagen): con la 05 las piernas ya no salen transparentes en el simulador.

## 07 (en pruebas)
- Capturas nuevas del usuario con la 06 (60 fps, imagen con HUD): w16 (23316) y w24 (23324) andando sobre la cuadricula
  amarilla girando la camara; m53 (23153) moto a 30 fps; 23287 menu de ajustes; 23059 pantalla de inicio. Puntos de
  prueba del HUD: 8 de 8 jugando, 0 en los menus (el modo menu no salta jugando).
- Las lineas del suelo rotas al pasar rapido: con solo la geometria salen enteras; las rompe la re-iluminacion. De ella,
  la parte de la luz quieta (SST2) se enganaba con la pintura amarilla (cambio de luz con el azul casi quieto).
- SSTQ_ON: luz quieta solo si el cambio tiene forma de sombra (el color que menos cambia >= 35 % del que mas; azul <= 1.3
  rojo). Simulador con verdad: y60_3 .0499->.0489, y60_4 .0639->.0621, w24_1 .1768->.1748, w16_2 .1510->.1469; el resto
  igual (nn_2, r60, c60, am, s41, s86, m43, moto, por, c30).
- Probado y NO adoptado (banco con verdad): EPS 30, DEL .06, INF (.08,.2), DELU (.02,.06): igual. STEX 0, SRC apagado:
  igual. Sin HOLES: peor. Sin re-iluminar nada: lineas mejor, sombra de la moto mucho peor.
- La misma prueba de forma (el que menos cambia >= 35 % del que mas) tambien en la sombra que se mueve (SSTB): la raya
  amarilla pasaba como "sombra azulada". Simulador: y60_3 .0489->.0474, y60_4 .0621->.0612, w24_1 .1748->.1745,
  w16_2 .1469->.1462; el resto igual. Quitar SSTB del todo mejoraba las lineas igual pero empeoraba la sombra (2287,
  16495, 620); con la prueba de forma, la sombra queda igual.

## 08
- GSH_ON: con una sola muestra del juego, Uraw=0 si el cambio de luz (Lt contra Lb) no tiene forma de sombra (signo
  comun y el que menos cambia >= 20 % del que mas). Rafaga 31154 (giro violento, 300-550 px/imagen): la mancha amarilla
  transparente junto al brazo desaparece en el simulador. Simulador con verdad 07->08: y60_3 .0474->.0471, y60_4
  .0612->.0605, w24_1 igual (mejor %), s86_3 mejor; algo peor (+.0001): am_3, s41_3, m43_1, moto_1, w16_2.
- En todos los pixeles (no solo una muestra) ayuda mas en la cuadricula pero empeora la sombra que gira (620) y 2287.
  Lo contrario (solo re-iluminar cuando NO tiene forma de sombra): peor en todo.
- Probado sin mejora: dilatar el punto mas cercano 5x5/7x7 (pelo), HSRC/SRCS/HOLES/NOUU en las franjas.

## 09
- OKMV_ON (geoResolve, despues del relleno de huecos): con movimiento >= 64 px, P no vale si el movimiento propio de P en
  p (MP) proyectado sobre el vector del punto no esta entre 0.3 y 3 (la rueda va con la camara: ~0). Rafaga 35863 (tunel,
  4x, t=.25): la rueda duplicada casi desaparece (antes: muestras del juego distintas por los reflejos -> se elegia la
  imagen mas cercana en el tiempo, P, que tenia la rueda delante del suelo).
- Banco con verdad: 16496 .0504->.0490 (centro .0926->.0861); casi igual en 2287, 16495, 6441, 5992, 6186 (+.0001-.0003).
- Sombra que cambia de forma (correr 34173, moto girando 34531): GEOKS/GEOKT (dejar re-iluminar donde la luz cambia solo
  en t): sin efecto hasta quitar tambien GEOC; entonces mejora la sombra que gira (620 .1227->.1206) pero rompe la
  cuadricula (5992 .0448->.0487) aun con prueba de forma. No adoptado. Haria falta seguir la sombra a mas resolucion.

## 10 (medicion)
- Igual que la 09 en imagen. provider.cpp: 15 marcas de tiempo por pareja (NTS) en vez de 5; log "gpuMs detalle" y
  "media detalle" por familia de pases; muestreo cada 31 imagenes reales en vez de 61.

## 11
- Rafaga 577 (paso de cebra, moto quieta, camara girando 77-350 px/imagen): rayas rotas en rombos. Causa: SST2 (luz quieta,
  prueba de tres sitios) se dispara por el patron repetido (P(x) y C(x) leen rayas distintas con la misma luz en grande; el
  cambio blanco/gris pasa la prueba de forma) -> SSTF fuerza U=1 con la luz equivocada. Y lo que quedaba: SSTB (sombra que
  se mueve) con el asfalto azulado (raya -> asfalto parece "mas oscuro y mas azul").
- SSTS_ON: si la busqueda vale en las dos imagenes (bothS) y su luz difiere de la quieta > .10 (log) -> no hay luz quieta.
- SSTA_ON: luz pegada al suelo: lpC(x) ~ lpP(x+M(x)) y lpP(x) ~ lpC(q) con q+M(q)=x (2 pasos), |M| > 4 px -> no hay luz
  quieta ni sombra que se mueve (att tambien en SSTB).
- Banco (pixeles de 577 que se apartan de la geometria > .15 en la zona del paso): 36047/24637/238/3051/37085/33922 ->
  725/418/238/1313/1503/969 (lo que queda: huecos junto al personaje). Solo SSTA: 3867/3216/...; solo SSTS deja rombos
  con mucho giro (pares 4 y 5: venian de SSTB).
- Simulador con verdad 10->11: igual en nn, s86, mb, rn, y60, r60, am, s41 (+-.0002); cw_3/cw_4 mejor; cw_1 "peor"
  (.0956->.1012) pero es la verdad de dos pasos con el giro acelerando: la imagen real esta desplazada respecto a la
  interpolacion lineal y los rombos (mezcla) la tapan por casualidad. Visualmente 11 = rayas limpias.
- Lo contrario (vetar cuando la luz NO va pegada al suelo): deja los rombos. Shader = banco (.0052 en la zona).

## 12
- Medicion nueva: en el instante real de la imagen del medio (t*, tstar.py; a fps altos las imagenes reales no salen a
  intervalos iguales). Oraculo: con la luz verdadera la sombra llega a 91-95 %; lo que falla es la luz en t.
- SXD_ON (al final de composeA, escribe el resultado y marca rec[3]=2): las dos muestras del juego validas y su luz
  (media de los tres colores, log) cambia > .30 entre P y C. Cambio del suelo que esta en x en C: dCx = lg lpC(x) -
  lg lpP(x+m); en P: dPx = lg lpP(x) - lg lpC(x-m). Entra en sombra (dG<0): estado de C si dCx < -.2; sale (dG>0): C si
  dCx > .2; si no, P. Solo decisiones claras (|dCx| > 1.5*.2, o < .1 para P), confirmadas desde P (|dPx| < .2 si C, > .1
  si P) y sin que la luz de la busqueda (si vale) lleve la contraria. Se escribe gC o gP tal cual.
- Banco a t*: m290_3 78.9->79.9, m290_4 81.5->87.7, y60_2 82.4->83.3, y60_3 86.0->87.2, mb1 95.1->94.9, mb2 94.0->93.8,
  w11 =, rn1 -.2. Sin la puerta de la busqueda: m290_3 81.6 pero mb1 94.3 (la camara girando alrededor de la moto: la
  sombra no va con la pantalla). Lo contrario (elegir el otro estado): mucho peor en todo.
- Probado y no adoptado: luz con flujo DIS sobre la imagen borrosa, SNAP (luz de una sola imagen), LF/LF2 (campos de luz
  sin pintura: rompen la imagen), sombra que va con el objeto (V del objeto mas cercano por homografia: peor),
  coherencia por zona (igual), HOLEX2 (mezclado).
- Shader = banco (emulador, t=.5): .0043-.0055.
- En desarrollo (banco nova10 SXS, no esta en el shader): sombra fina que barre el suelo (la porcion de suelo esta
  iluminada en P y en C, pero el suelo que hay en x en C entro en sombra y el de x en P estaba en sombra): oscurecer con
  el factor medido en esos dos trozos de suelo. Sombra +0.4 a +2.4 (y60, m290_1) pero sin la comprobacion de que las dos
  medidas coinciden oscurece bordes de pintura (y60 zona .067 -> .211), y con ella nn2 (30 fps) empeora (.0219 -> .0222).

## 13
- Causa del garbling de menus (captura 7080, menu Graficos a 1440p; video de la lista de recompensas): halfDown hacia la
  busqueda con la imagen limpia (sin HUD) siempre que el juego la diera; en un menu la limpia es el fondo quieto -> vectores
  0 -> en el modo menu (solo busqueda) se mezclaban las dos posiciones del menu (texto doble, rayado arriba/abajo de las
  cajas blancas). El emulador con HUD (expraf/export con HUD=1: PH/CH, cleanPair=cleanCurr=1) reproduce la GPU (.0003).
- halfDown: la limpia solo si ESTA imagen cumple la prueba de 8 puntos (>= 6, la del pintado); si no, la que se ve.
  Emulador: el menu sale en su sitio (sin texto doble); quedan algunos huecos en letras y rayitas entre filas (el panel es
  translucido: fondo quieto + texto que se mueve). Juego con HUD (mb, m290, y60, w11, rn, r60 con HUD=1): igual que la 12.
- provider: realFrameTick (QPC por imagen real; tiron = > 2.5x mediana de 64 y > +20 ms; log), tecla 8 (cazador),
  pareja anterior al empezar (a.*[i^1], sin inventada), capBudget 25, "tiempo q ms= normal= tiron= anterior=" en la cabecera.
- Hipotesis a comprobar con el cazador: los tirones y las cinematicas rompen la imagen porque la imagen sin HUD no es del
  mismo momento que la que se ve (o falta) -> la prueba de 8 puntos falla y el pintado usa la que se ve, pero la busqueda
  usaba la limpia. La 13 ya lo cubre si es eso.

## 14
- Capturas de la 13 (1440p, render 1705x960, ~40-55 fps): 2460 inicio (bien con la 13; casi todas las imagenes del juego
  son iguales), 2493 vuelta de un menu con corte de camara sin reset (|M| mediana 2229 px -> mezcla rota), 2499 menu de
  ajustes desplazandose (con la 13 aun roto: filas iguales + saltos grandes), 2526 a pie con la camara girando rapido
  (bordes del pelo, pierna de atras doble, trozos del paso de cebra junto a los pies), 3023 ulti (el brillo de la espada
  sale doble/roto: el brillo no tiene vectores), 3280 borde de sombra (11 y 13 iguales: 0.06-0.1 % de pixeles; el fallo es
  la sombra fina que barre el suelo), 3524 giro brusco (~90 grados por imagen: vectores 0 o absurdos).
- CUT_ON: en composeA, 16 puntos (rejilla 4x4) del movimiento; si >= 8 tienen |m| > .35*ancho -> imagen real. Capturas de
  juego (m350, mb, m290, w11, cw, rn, y60, r60, nn, s86, c60, m53, am, s41, 2526): 0 votos. 2493_0: 12, 3524_1: 9.
- MENU_ON: hudMatches <= 1 -> imagen real (antes o15). Emulador: 2499_1, 2493_0, 3524_1 = imagen real; 2493_1 igual que 13.
- Pendiente: tecla 8 (en los logs enviados no aparece "tecla 8"), brillo sin vectores (ulti), bordes del personaje con la
  camara girando, sombra fina que barre (SXS).


## Nova15 (2026-12-09) — luz pegada a la pantalla (LPP_ON)
- Causa medida (capturas 6019 a 30 fps y banco de dos pasos): la sombra de lo que sigue la camara se queda casi quieta en
  pantalla; la imagen real del medio coincide 81-96 % con la sombra "quieta en pantalla" y 23-78 % con la "arrastrada con
  el suelo" (lo que hacia la geometria). Parejas reales consecutivas: hay cambio de luz respecto al suelo en todas
  (no es una sombra que el juego actualice cada dos imagenes).
- Pases nuevos (una vez por pareja real, no dependen del instante): shClear (mediana de 16 movimientos y cercania del
  suelo), shEvid (1/2: cociente de cada trozo de suelo con el mismo en la otra imagen -> sombra/luz sin pintura; si no
  cambia, la otra imagen en el mismo sitio; si no, el tono azulado solo si es claro; objeto seguido = poco movimiento y
  cerca), shQuad/shBlurH/shBlurV (1/4: zona donde P y C coinciden en pantalla), shNear0/1 (1/32: cerca del objeto
  seguido), shFill (1/4: lo que no se sabe, por vecinos de color parecido; junto al objeto).
- composeA, al final: en la zona y cerca del objeto, si alguna muestra del juego tiene otra luz que la de ese sitio de la
  pantalla: se elige la que la tiene, o se re-ilumina (factor de sombra medido en la imagen) si ninguna. Comprobaciones:
  el suelo resbala >= 24 px (a 1920), estado claro, lejos del objeto, no si aqui la luz va con el suelo, y la diferencia
  real de las dos muestras cuadra con sus estados.
- Banco (Python, sombra en el SUELO sin objetos, t*): m290_1 74.9->96.8, m290_2 68.1->89.1, m290_3 54.3->83.4,
  m290_4 75->88.6, c60_1 87.8->88.7, r60 77->82-86, y60_1 87.2->87.5 (fuera +0.3 %), w11/nn/mb/cw/s86/m53/am sin cambio.
- Emulador (t=.5): m290_1 64.3->88.4, m290_3 43.1->69.3, r60_1 70.4->77.4, c60_1 86.8->88.2, y60_1 69.4->69.9,
  w11_1 y nn_2 igual. 6019 (30 fps reales): las manchas blancas grandes de las parejas 1 y 2 pasan a sombra.
- Prototipo y pruebas: lsfg/sfield.py (pantalla5 = lo del shader), /tmp/sfb.py (banco), NOTAS_sombra.md parte 13.

## DeltaFG16 (2026-12-09)
- LPP de la 15 + tres reglas (ver LEEME): KABS .25 (lppKabs, L de la imagen anterior en shL[6]), plano de profundidad
  del suelo (shClear: 48 puntos, RANSAC 64, shL[7..10]; lppPlane3 en x y en c a +-8 px), MINCH .1 (candidato en lppC,
  cambio respecto a la 14 en lppD -- en composeA si lo pinto SXD, en composeB si no --, pase nuevo shMin con media 5x5).
- shL pasa a 16x1; texturas nuevas lppC (RGBA16F) u101 y lppD (R32_UINT) u102; workCount 103.
- Emulador (hlslchk/run16.cpp, emu16.sh; t=.5), IMG frente a la 14 (15 -> 16):
  m290_3 +5607 -1308 -> +5438 -1031 (sombra 69.3 -> 75.9); m290_1 -609 -> -374; k15 -3244 -> -244; s86 -32 -> 0;
  c60 +3567 -1370 -> +2007 -281; y60 -1465 -> -529; r60 +1695 -1977 -> 0 0 (sin plano: no actua); am -707 -> -398; w11 0.
- Sin compilar con DXC aqui (no hay DXC en este entorno): solo el emulador C++.

## DeltaFG17 (2026-12-09)
- Sobre la 16: GEOPLT en composeA (okP, okC, peak|gP-gC|<.1, trS<.90, plano en x y a +-16 px -> Uraw=0, rec[1]=0 antes del
  blur de composeB; texRaw intacto), AGREE en lppApply, flags antes de guardar konst, historia KABS con marcas (reset,
  arranque, sin geometria, cnt<=100, corte interno), sumas a escala 32 (sin desbordamiento), plano con closeness(),
  reset si cambian escala/formato de vectores o profundidad.
- Emulador (t=.5), frente a la 16: c60 +14033 -1941 (err .0258 -> .0250, sombra 88.0 -> 89.7); m16_1 +7126 -1290
  (.0424 -> .0422); am +14953 -1350 (.0884 -> .0874); k15 +242 -478 (.0254 -> .0255); m290_3 +1375 -1920 (.0449 -> .0450);
  w11 +4 -245.
- Sin compilar con DXC aqui: solo el emulador C++.
