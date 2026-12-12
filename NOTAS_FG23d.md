# DeltaFG23d: lote 4 de rendimiento (misma imagen)

Base: DeltaFG23c. Script: `pruebas/opt_auditoria/aplicar_lote4.py <arbol>` (adaptado de optimizar.py de la auditoria
de FG23b: sus anclas eran de FG23b; A4 ya estaba en FG23c).

## Cambios
- P1 occ fusionado: clearZ borra occ (dominio igual: despacho zw0 x zh0 con id < grid(), como clearOcc) y splatZ escribe
  occ justo despues de sourceT con la misma clave (CPPID_ON=0: keyAtT(best, rawP, t)), el mismo destino tpOcc y los
  mismos 4 InterlockedMax. splatZ no lee occ; occ solo lo leen evidence y geoResolve, despues de la barrera de splatZ.
  Sustituye a la agrupacion P1 de FG23c (fuera AGRUPAR.off). Los puntos de entrada clearOcc/splatOcc siguen en el
  shader pero no se despachan. TS7 queda junto a TS6: el tramo splatZ del log incluye la ocupacion.
- P2 donR: se inicializa en initBypassRec (salidas tempranas); en la ruta completa se escribe siempre (registro con
  BIDIR, 0 sin BIDIR). El shader de depuracion conserva su inicializacion.
- P3 trust: trustCAt/trustPAt solo si okC/okP (consumidores: (ok ? 1 : 0) * tr y oneC/oneP * tr; tr es finito >= 0).
- P4 SSTS: solo si useS (veto puro). P5 SSTA: aC primero; sin aC att sigue en falso. P6 ganancia solo con RELIT.
- P3-P6 y P1 en los dos shaders (debug = normal en el replay).

## Verificacion (replay CPU)
- Por defecto 8 rafagas + 32254: identico a FG23. Sin cache (source original): identico en las 9.
- LPP.on (23357 24221 6003); RELIT.off, GAIN.off, SSTS.off+SSTA.off (23357 24221 6003) frente a FG23 con la misma mascara:
  identicos. BIDIR.off: 8 rafagas = FG20. Depuracion = normal (23357, 6003, 32254).
- donR volcado (FG_DUMP_DON): identico a FG23 en 32254 (BIDIR) y 23357 (BIDIR.off).
- DXC cs_6_6 / cs_6_0 y DLL sin errores ni avisos. Sin medida GPU.

## Preguntas de la auditoria
1. P1-P6 integrados y verificados en el banco real (arriba). El ahorro en ms solo se puede medir en NTE.
2. SOURCECACHE.off ya existe desde FG23c (bit 11 de options, puesto por el proveedor; no ocupa los 48 interruptores).
3. clearZ cubre todo R (mismo despacho y guarda); ninguna ruta de depuracion ni de captura lee occ antes de splatZ
   (la captura de intermedios no incluye occ; los lectores son evidence y geoResolve).
4. La cache solo actua en la fase 1; 4x y GPU: pendientes de medida en NTE. cs_6_0 compila; certificar en GPU sin SM 6.6.
5-6. Costura de GEOLUZ, rueda con gran giro y pintura azul repetida: son trabajo de calidad, fuera de este lote.
7. Si: el lote de rendimiento no lleva ningun cambio de calidad.
