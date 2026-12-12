# DeltaFG29 · Silueta única

Base de código: FG28. El defecto era una copia transparente de las ruedas y, en algunas escenas, de objetos en los bordes de pantalla. La corrección se validó en el juego con Silueta única antes de combinarla con la iluminación de FG29.

## Origen de la copia

La vista de pesos distingue la geometría del juego en rojo y la búsqueda óptica en azul. Ambas podían aportar muestras de una posición equivocada. El píxel resultante conservaba la silueta real y dibujaba parte de ella otra vez sobre el asfalto.

- En la ráfaga 803, el segundo interpolado recibe en `(767,964)` un aporte geométrico de aproximadamente 43 % de la muestra de C en `(860,987)`, en el borde de la rueda. Su movimiento es de unos 75 px. En el asfalto de destino es de 171 px.
- En la misma imagen, la búsqueda óptica aporta el 98 % en `(1206,1033)` con un desplazamiento de unos 10 px, frente a unos 234 px del asfalto de destino.

Silueta única comprueba el movimiento y la profundidad del destino, el movimiento de la muestra y la estabilidad de la apariencia en las dos imágenes reales. Si las muestras que pesan en el resultado arrastran un contorno fijo y ambos fotogramas reales confirman el sitio, la composición toma ese sitio en pantalla. El modo de debug pinta esa contribución de blanco o gris claro. El ajuste corrigió visualmente las copias de ambas ruedas en el replay de la ráfaga 803. La prueba en el juego también redujo la transparencia de los bordes de pantalla.

## Prueba de sombra

FG29 parte del perfil de Silueta única y permite combinarlo con los controles de FG28. El perfil editable del ZIP deja los controles de iluminación en `Interruptores_disponibles`. Con `SILUETA_UNICA.on`, la ruta existente de sombra LPP actúa donde tiene evidencia. Para apagarla se coloca el interruptor existente `LPP.off` en `DeltaFG_interruptores`. En los píxeles ya recuperados por Silueta única, esta conserva la prioridad sobre LPP. Las rutas de iluminación que dependen de BIDIR conservan esa dependencia.

La tecla **0** permite alternar entre Silueta única sola y Silueta única con los interruptores de la carpeta. Con `SOLO_INTERPOLADOR.on`, la referencia es el interpolador base solo. Las opciones de geometría extra incluidas como archivos `.off` se reactivan retirando esos archivos de la carpeta activa.

La combinación con LPP es experimental. La sombra duplicada fuera de la zona gris está documentada en la grabación de las 09:42:33 y queda por validar en el juego con esta combinación.
