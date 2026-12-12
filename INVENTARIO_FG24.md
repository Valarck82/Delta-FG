# Inventario de escritores y consumidores (FG24, src/deltanova.hlsl)

Bloque 1 del plan acordado con ChatGPT (fase 0). Lineas de FG24 normal. La version de depuracion
(debug_provenance.hlsl) tiene los mismos escritores con etiquetas extra en rec[3] (ver al final).

## Colores de composeA: og (col[0]), relit (col[2]), o15 (col[4])
Con transfer != 0 cada color ocupa una palabra RGB10A2 (col[0], col[2], col[4]); col[1], col[3] y col[5] quedan libres
para metadatos. Con transfer == 0 (HDR lineal) cada color ocupa dos palabras f16 y col[1/3/5] son colores.

| Recurso | Escritores | Consumidores |
|---|---|---|
| og (col[0]) | composeA 2230 (og final: geoResolve, GEOLUZ fina, o LUZ24) | composeB 2457; franjaWeight 2359 |
| relit (col[2]) | composeA 2231; SXDLUZ 2309 (sobrescribe) | composeB 2457 |
| o15 (col[4]) | composeA 2232 | composeB 2457 (mezcla, fl&1, fl&4); franjaWeight 2359 |
| col[1] (FRANJA) | composeA 1873 (borrado, solo FRANJA on), 2056 | franjaWeight 2344, 2350 |
| col[3], col[5] (SXDSUAVE) | composeA 1874 (borrado, solo SXD antiguo), 2315-2316 | sxdSoft 2382-2390 |

## Registros
| Recurso | Escritores | Consumidores |
|---|---|---|
| rec[0] = (texRaw, Uraw) | initBypassRec 1859; composeA 2240; SXDLUZ 2310 | composeB 2403 (halo 14x14: texRaw del 5x5 y Uraw) |
| rec[1] = (termino A, singleTerm) | initBypassRec 1860; composeA 2241; SXDLUZ 2311 | composeB 2411 (nucleo 10x10) |
| rec[2] = (gw, inc) | initBypassRec 1861; composeA 2245; SXDLUZ 2312 | composeB 2412 (gw de vecinos), 2464 (inc) |
| rec[3] = banderas (1 hueco/HOLES, 2 pintado, 4 silueta) | initBypassRec 1862; composeA 2265; SXD antiguo 2317 | composeB 2429 (fl) |
| donR (clase 0-2, vetoU 3, vetoO 4, valido 5, HUD24 6, libre 7, k HUD24 8-15, D f16 16-31) | initBypassRec 1863; composeA 2269-2270 | composeB 2425 (COMPB2), 2486 (HUD24) |
| lppC, lppD | composeA 1872, 1875, LPP 2328-2329; composeB 2496 | composeB 2495; shMin 2503, 2509 |

## result (la imagen final)
| Escritor | Condicion |
|---|---|
| composeA 1877, 1881, 1887, 1909 | salidas tempranas: reset, corte, menu, HUD (sin HUD24) -> imagen real |
| composeA 1941 | sin profundidad -> busqueda (o15) |
| composeA 2317 | SXD antiguo (SXDLUZ apagado) -> muestra de P o C entera |
| composeB 2493 | camino normal |
| shMin 2511 | LPP encendido -> candidato LPP |

## Orden de las rutas que cambian el RGB en composeB (2457-2493)
1. mezcla principal: outc = lerp(lerp(og, o15, STEX*A), lerp(relit, o15, inner), U); U, A, inner suavizados 3x3
   (COMPB2: solo vecinos de la misma clase/profundidad; vetoU -> U <= local; VALOPT y vetoO -> A <= local; inner sin limite)
2. FRANJA (franjaW, solo FRANJA on)
3. HOLES: fl&1 -> o15 entero (sin consultar vetos)
4. silueta: fl&4 -> lerp(outc, o15, inc)
5. silueta quieta: inc > 0 y P/C quietos -> lerp(outc, lerp(P, C, t), inc)
6. SXDSUAVE (col[3] con bit 30; solo SXD antiguo)
7. HUD24 (donR bit 6) -> oC + k (outc - bC)
8. (despues de composeB) shMin: LPP

## Autoridades y excepciones vigentes
- LUZ24 (composeA): og = relit; Uraw = 0 + vetoU; rec[1] = 0; vetoO; rec[2].y (inc) = 0; fl&4 apagado; SXD saltado.
  No le afectan: HOLES (fl&1, puede ponerla en o15), FRANJA y LPP (apagados por defecto). Su proteccion en composeB
  depende de COMPB2 (vetos) y VALOPT (veto de A).
- GEOPLT: preferencia suave (pesos a cero antes del suavizado; los vecinos pueden devolverlos, a proposito).
- HUD24: composicion final propia (donR bit 6).

## Depuracion (debug_provenance.hlsl)
rec[3] usa los 32 bits: 0-2 banderas, 3-7 salida temprana, 8-15 clase, 16-19 GEO/SST/GP/GC, 20-21 LPP, 22-23 OP/OC,
24-27 motivo, 28-31 FILLED/MISSING/EXIT/BOTHS. dbg[0..4]: pesos efectivos, gP, gC, desplazamientos P y C.
Bit libre comun a normal y depuracion: donR bit 7.
