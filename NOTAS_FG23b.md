# DeltaFG23b: rendimiento sin cambiar la imagen

Base: DeltaFG23 (src congelado). Script: `pruebas/opt_auditoria/aplicar.sh <arbol>` (copias de los scripts de ChatGPT,
leidos y comprobados uno a uno).

## Cambios (todos exactos en la imagen final)
1. Cache de `source` en `selA` (auditoria ampliada FG22, P1, variante empaquetada, sin VRAM ni descriptores nuevos).
   `selU` guarda en `selB` la decision de perspectiva (bit 0) y el vecino ganador (codigo 0..8, 9 = sin profundidad);
   `selBlurH` guarda en `selA` el contador entero de la ventana (6 bits) y el vecino; `selBlurV` reconstruye el mismo FP32.
   splatOcc, splatZ, splatV, transportP y geoResolve leen el vecino en lugar de buscar el maximo 3x3 (unos 30 M de lecturas
   de profundidad menos por pareja a 1506x847). Solo en la fase 1 (2x y la primera de 4x); las demas usan la ruta original.
   Interruptor: bit 11 de `options` (el original usaba FON2(14u), que en FG23 es OCUPA). El proveedor no lo pone: siempre activa.
2. FRANJA apagada: no se borra col[1] (nadie lo lee).
3. SXD antiguo: con SXDLUZ y SST encendidos no se escriben col[3]/col[5] ni se ejecuta sxdSoft (no puede actuar).
4. SSTA: `att` solo si useS o la rama de rescate lo puede usar.
5. HOLESGEO: occNear termina al primer positivo (OR existencial).
6. evidence: sin visibilidad (visP/inC/inP) sale antes con un=at=0.
7. ShEvid con LPP apagado (sin INTERMEDIOS ni depuracion): iter=1, mantiene la historia de KABS y GEOPLT pero no clasifica shK.
   Los pases siguientes reponen las constantes (dispatchSize/dispatchZ/dispatchLevel), comprobado en provider.cpp.
8. OCUPA/GEOLUZ (auditoria FG23 P1-P4): predicados baratos antes de leer texturas, supX diferido, centros de ventana
   reutilizados, cociente de luz solo si stX && stD.

## Verificacion
- Replay CPU (sm66, mismo plan que FG23): 23357 23908 24221 23966 23994 6003 15591 24229 (FG_OFF=2048 FG_OFF2=5120) y 32254
  (FG_ON2=1): identicos bit a bit a FG23.
- LPP.on (FG_OFF=0): 23357 24221 6003 identicos a FG23.
- BIDIR.off (FG_OFF=0 FG_OFF2=1): 8 rafagas identicas a FG20.
- DXC cs_6_6 y cs_6_0 (FG21_I64=0) de los dos shaders y la DLL compilan sin errores.
- Sin medida GPU: los ahorros son lecturas logicas, no ms. Medir en NTE.

## Hallazgos de la revision (sin cambios de calidad en esta build)
Ver NOTAS_FG23.md, seccion "Revision de las auditorias ChatGPT".
