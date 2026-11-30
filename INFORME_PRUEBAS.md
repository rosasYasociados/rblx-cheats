# INFORME DE PRUEBAS · Preparación técnica previa a UPDATE 08 (revisión 2: corrección de FalseAlarms.start())

Todas las pruebas se ejecutaron de verdad en Chromium sin interfaz, con el contexto **sin red** (cualquier petición que no sea `file:` se aborta y se cuenta). Los números son los de la última ejecución de cada grupo sobre el `index.html` de este paquete.

## 1. Corrección de `FalseAlarms.start()` (esta revisión)

- **Cambio**: una condición en `src/js/falsealarms.js`, línea 218: `if (a || view || isOpen) return false;` antes de crear la alerta. Es la única modificación de ese archivo; el resto es idéntico a la entrega anterior.
- **Verificado**: el compilado difiere de la entrega anterior **solo** en el bloque `falsealarms`.

| Sondeo: 3 llamadas seguidas a `start()` | Resultados | Tarjetas | Alertas activas |
|---|---|---|---|
| ANTES | true, true, true | 3 | 1 (las anteriores quedaban huérfanas) |
| DESPUÉS | true, false, false | 1 | 1 |

Pruebas añadidas a la batería (todas OK): `start()` repetido no duplica; con la investigación abierta tampoco; con el resultado en pantalla sigue bloqueado; tras cerrar vuelve a crear una alerta nueva (comportamiento conservado).
Aparición **natural** (sin `start()`): primera alerta a los 22,2 s (rango esperado 18–30 s), máximo 1 tarjeta simultánea, expira sola a los 75,0 s con «alerta ignorada», −5 pts y registro en el Event Log, sin errores de JS.

## 2. Corrección de `reactor.speed` (verificada de nuevo sobre el compilado final)

Ventana de 6 s reales; misma falla (Short Circuit) y mismo estado forzado.

| Velocidad | Plazo de falla consumido ANTES → DESPUÉS | Riesgo +%/6 s ANTES → DESPUÉS |
|---|---|---|
| 0,5x | 2,33 s → 6,13 s | +4 → +11 |
| 1,0x | 4,27 s → 6,13 s | +8 → +11 |
| 3,0x | 13,80 s → 6,00 s | +22 → +11 |

`runtime` mostrado (resolución de 1 s): 6 s a 0,5x y 1x, 7 s a 3x (±1 s por el redondeo del reloj mostrado).

Escalada de un fallo de módulo (2.º fallo esperado a los 18 s reales): ANTES a 0,5x → 1/1 y a 3x → 2/2 (escalaba antes); DESPUÉS a 0,5x y 3x → 1 fallo a los 15 s y 2 a los 21 s.
GAME OVER por riesgo máximo: 14,4 s a 1x y 14,2 s a 3x.

## 3. Resultados por grupo (nuevo = esta revisión; original = línea base, última ejecución)

| Grupo | NUEVO | ORIGINAL |
|---|---|---|
| Carga y módulos | 4/4 | 4/4 |
| Controles START/PAUSE/RESUME/RESET/sliders | 10/10 | 10/10 |
| 6 módulos ON/OFF | 6/6 | 6/6 |
| 5 fallas + minijuegos + reintento + completar Short Circuit | 18/18 | 17/18 |
| Sandbox (11 eventos, estados, interruptores, confirmaciones) | 23/23 | 23/23 |
| 5 apagones (4 completados de principio a fin + derrota eléctrica) | 16/16 | 15/16 |
| GAME OVER a 1x y 3x + reinicio | 9/9 | — |
| False Alarms (incl. anti-duplicación) + Visual Damage | 19/19 | 15/15 |
| Ajustes, sonido, persistencia | 5/5 | 5/5 |
| Responsive 390 / 820 / 1440 px | 3/3 | 3/3 |

Memory Sequence aislado ×3: 3/3 OK (ejecución de la revisión anterior; el código de ese juego no ha cambiado).
Cada grupo incluye además 2 comprobaciones transversales (cero peticiones de red y cero errores de JS/consola): pasaron en **todas** las ejecuciones de esta revisión.

Historial de fallos observados (nada oculto):

- **Original, Overproduction**: 22,1 s reales (esperado 10–15 s); en el nuevo 13,3 s. Es el defecto de reloj de `reactor.speed`.
- **Memory Sequence (jugador automático), pasadas largas de apagones**: nuevo 1 fallo en 3 pasadas (las otras 2 OK), original 1 fallo en 1 pasada; 6 de 6 OK en ejecuciones aisladas (incluida CPU a 1/4 ≈ 16 fps). Causa no determinada, **sin cambios especulativos**. **Incidencia abierta** para investigar más adelante (conviene probarla a mano en el iPad).
- Errores de mi propia prueba, ya corregidos: selector de interruptores obsoletos en ELECTRICAL; tolerancia de tiempo del GAME OVER.

## 4. Qué NO se probó o se probó solo parcialmente

- Completar con éxito **Cooling Valves**, **Shields (7–11 grietas)** y **Code Breaker** (solo abrir, dibujar, cerrar y reintento). Sí se completaron: Short Circuit, Electrical Emergency, Calibration, Memory, Key Search/Generator, External Power (3 escenarios) y Total Blackout.
- La rama «alerta REAL» del diagnóstico de sensores (depende del azar; se verificó el caso de falsa alarma, el cálculo de puntos observado y la expiración).
- Dispositivos reales (táctil, audio audible) y partidas de horas.

## 5. Offline

Todas las ejecuciones con red cortada: **0 peticiones**. El compilado solo contiene el espacio de nombres SVG (`http://www.w3.org/2000/svg`), que no es una petición. Singleplayer y Sandbox funcionaron completos.

## 6. Hallazgos previos (no tocados, conservados)

1. El estado forzado del Sandbox (y sus interruptores) sobrevive al reinicio: `reset()` solo lo limpia «Restaurar estado estable». Comportamiento del original.
2. El recorte de `dt` a 0,05 s retrasa la animación final del GAME OVER en equipos lentos (cosmético, previo).
3. (Resuelto en esta revisión) `FalseAlarms.start()` sin guardia de una sola alerta.
