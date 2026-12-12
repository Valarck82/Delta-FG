# DeltaFG28: modelo único de correspondencia P→C (CORR) + botón SOLO INTERPOLADOR

Base: FG27. Con CORRT.off y CORRR.off, FG28 es FG27 bit a bit (replay en CPU, las 14 capturas). Cambios de fuentes:
FG28_desde_FG27.patch. Prototipo y bancos: FG28_replay_correspondencia.zip.

## 1. Botón SOLO INTERPOLADOR (tecla 0 o SOLO_INTERPOLADOR.on)
- **Qué apaga:** todo lo nuestro de una vez: los dos bancos de interruptores (BIDIR incluido), los bits del proveedor
  (LUZ24, HUD24, C1, LUZSUAVE, VELP, HUECO24, UNILAT, LUZT, TRAY, CORR) y el OKMV que FG27 dejó en el núcleo, con su
  propio bit (flags 13).
- **Qué queda encendido:** MENU y CUT, que solo ponen la imagen real en menús y cortes de cámara.
- **Qué queda funcionando:** el interpolador base: la geometría de C llevada a t con su relleno, la búsqueda óptica y la
  mezcla.
- **Comprobado:** FG28 en modo SOLO = FG26 con todos los .off copiados, bit a bit (58641, 0 de 3.686.400 palabras).
  Es la misma combinación que usaste a mano en esa captura.
- **Uso:** la tecla 0 conmuta al momento y el log lo apunta. Una captura con la tecla 9 guarda el estado, así que el replay
  lo reproduce.

## 2. CORR: una sola correspondencia P→C para el transporte de P y el relleno
- **El modelo:** el desplazamiento P→C de un punto de P es −z·m, donde m es su movimiento P-1→P y z un número complejo
  (escala y giro).
- **Dónde se mide z:** donde C ve el punto, con el escritor de covP: z = vC / m.
- **Cómo se extiende z:** a lo que solo ve P, con un JFA en espacio + profundidad (pasos 256..1) y una reunión: mediana
  de los donantes de su superficie a ±r y ±r/2.
- **Sin autoridad:** si no hay donante de su superficie a menos de 192 celdas, manda FG27 tal cual.
- **CORRT (transporte de P):** donde hay campo, z·m sustituye a la razón de tiempos del juego × VELP/TRAY/PACEL. El mismo
  z lo usan PCAJA y la validación del propietario en geoResolve.
- **CORRR (relleno):** la iteración del hueco usa z·mP en lugar de mP (antes, razón 1).
- **Coste:** 11 pases nuevos a la resolución del render (semilla, 9 de JFA, reunión) y 4 texturas (unos 45 MB a
  1506×847). En el log, su tiempo cae en el tramo de splatZ. Hay que medirlo en el juego.

Resultados (replay en CPU, 14 capturas; FG27 como control):
- **Costura en la frontera con C directo, misma profundidad** (px de salida, mediana / p90; mediana de las 14 capturas):

  | ruta | FG27 | FG28 |
  |---|---|---|
  | P directo | 1,06 / 6,3 | 0,59 / 5,1 |
  | relleno | 1,52 / 13,5 | 0,37 / 3,4 |

  - Lo más grande: 52941, P directo 12,7 → 1,7 y relleno 30,4 → 1,3; 23994, relleno 4,3 → 0,15; 45957, relleno 1,8 → 0,3.
  - Cada interruptor actúa solo sobre su ruta: CORRT sobre las costuras de P directo y CORRR sobre las del relleno.
  - Peor: 23357, 23994 y 60490 en el p90 de P directo (+1 px).
  - Sin cambio: 58641 en el relleno, ~10 px tanto en FG27 como en FG28. La causa es otra y está pendiente.
- **Lo que mejora llega a su sitio, no se descarta:**
  - las celdas de P llevadas a t cambian entre −7 % y +1 %;
  - cambian de clase de donante entre el 0,06 % y el 1,2 % de los píxeles;
  - el reparto de clases no se mueve.
  - Excepción: 23966 pasa de 1.748 a 9.506 píxeles sin donante (0,26 %), en el borde con la furgoneta.
- **Defecto A:** 60490 sigue sin rayas en el cielo; el poste de 24221 y la furgoneta de 23966 se conservan.
- **No toca la apariencia:** el arco de la rueda en 58641 y la línea oscura de 45957 siguen. Es el bloque de apariencia, aún
  sin abrir.

## 3. Pendiente
- El relleno de 58641 (~10 px con cualquier razón).
- Los píxeles sin donante de 23966.
- El coste en GPU.
- Retirar VELP, TRAY y PACEL si CORR los iguala en el juego. Hoy solo actúan donde CORR se abstiene.
- Usar la «superficie» por continuidad de plano en lugar de profundidad igual: más cobertura, pero el error crece con la
  distancia, así que está pendiente de decidir.
