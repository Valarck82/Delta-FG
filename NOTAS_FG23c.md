# DeltaFG23c: lote 3 de rendimiento (misma imagen)

Base: DeltaFG23b. Script: `pruebas/opt_auditoria/aplicar_lote3.py <arbol>`.

## Cambios
- A4 (composeA, shader normal): rec[0..3] solo se inicializan en las 5 salidas tempranas (reset, corte, menu, HUD, sin
  profundidad). En la ruta completa no hay ningun return ni lectura de rec entre el inicio y las escrituras finales
  (rec0-2 y rec3 siempre escritos); solo composeB los lee. 4 escrituras de 32 bits por pixel menos (~59 MB por imagen a
  1440p). El shader de depuracion se queda como estaba (sus etiquetas).
- S6 (shClear, un solo hilo): el recuento de inliers de un trio termina cuando nin + puntos restantes <= mejor. La
  actualizacion exige nin > mejor, asi que el ganador, el reajuste y shL son los mismos (cota entera, sin redondeo).
- P1 (proveedor): ClearOcc + ClearZ sin barrera entre ellos, y SplatOcc + SplatZ igual. occ lo escriben solo
  ClearOcc/SplatOcc y lo leen solo Evid (evidence) y composeA (geoResolve); ClearZ/SplatZ escriben lvZ[0], covP, ownC,
  ownP; los dos splats solo leen selA/selB, profundidad y movimiento (escritos antes). Recursos comprometidos (sin
  aliasing). Se mantiene una barrera antes de todo consumidor. Cada dispatch conserva sus constantes (dispatchSize /
  dispatchZ). AGRUPAR.off vuelve al orden anterior. El banco CPU no puede validar barreras: se apoya en este analisis.
- SOURCECACHE.off (proveedor): pone el bit 11 de options -> source sin cache (ruta original).
- No aplicados: O2 (search, 15 celdas del nivel mas grueso: sin ganancia medible), S4 (solo con LPP.on), A7a/A7b (ya
  cubiertos: con LPP apagado no se borran lppC/lppD; col[1]/col[3]/col[5] ya no se borran en la configuracion por defecto).

## Verificacion (replay CPU)
- Por defecto (FG_OFF=2048 FG_OFF2=5120) 8 rafagas + 32254 (FG_ON2=1): identico a FG23.
- Ruta sin cache (source original): identica a FG23 en las 9.
- LPP.on: 23357 24221 6003 identicos. BIDIR.off (FG_OFF=0 FG_OFF2=1): 8 rafagas = FG20.
- Depuracion (debug_provenance, RANSAC sin S6) = normal en 23357, 6003, 32254.
- DXC cs_6_6 / cs_6_0 y DLL compilan sin errores ni avisos. Sin medida GPU.
