# TN_BOT v2.00 — EA de MetaTrader 5 para el patrón TN en oro (XAUUSD)

Archivo: `TN_BOT_v2.mq5`. Se escribió desde cero porque la v1.50 no estaba en el repositorio.
Tiene otro nombre y otro número mágico (150200) para que **no reemplace a la v1.50** en tu MT5.

> Aún no está compilado. Ábrelo en MetaEditor, pulsa **F7** y, si sale algún error, mándame el texto exacto.

---

## 1. Instalación

1. En MT5: **Archivo → Abrir carpeta de datos → MQL5 → Experts**. Copia ahí `TN_BOT_v2.mq5`.
2. Ábrelo en MetaEditor y compila con **F7**.
3. En MT5 abre un gráfico **XAUUSD M5** y arrastra el EA.
4. Activa **Algo Trading** y, en Propiedades → Común, marca "Permitir trading algorítmico".
5. **Cada vez que actualices el EA:** en Propiedades → Entradas pulsa **Restablecer** (Por defecto).
   MT5 conserva los parámetros viejos. El EA te avisa en el log cuando detecta una versión nueva.

---

## 2. Lógica, con un ejemplo

### Compra (verde-roja-verde)

| Vela | Color | Máximo | Mínimo |
|---|---|---|---|
| 1 | verde | 2648.0 | 2645.0 |
| media | roja | 2650.0 | **2644.0** (barre el mínimo de la vela 1) |
| 3 | verde | cierra en 2652.0 | |

- **Filtro CRT:** la vela media debe barrer la liquidez de la vela 1 (mínimo 2644.0 < 2645.0). ✔
- **Rango de la vela media:** 2650.0 − 2644.0 = 6.0 = **60 pips** (mínimo 60). ✔
- **Orden:** Buy Limit en **2650.0**, la punta de arriba de la vela media.
  El **SL va adjunto desde el envío** en **2644.0**, el extremo opuesto (regla de WSFunded).
- R = 6.0 · TP1 = 2656.0 (1:1) · **TP final = 2662.0 (1:2)**, también adjunto a la orden.
- **Cancelación CRT:** si el precio sube a 2650 + 50% × 6.0 = **2653.0** sin llenar la orden, se cancela (el movimiento se fue sin ti).
- **Invalidación:** si el precio liquida el 100% de la vela media (≤ 2644.0) antes de llenarse, se cancela.
- **Otras cancelaciones:** al terminar la ventana de NY, o después de 12 velas sin llenarse.

### Gestión después de llenarse

- Al llegar al **90% del TP1** (2650 + 0.9 × 6 = **2655.4**) se cierra el **75%**. Luego el SL pasa a **Break Even** (2650.0).
- El resto corre a **2662.0** o sale en BE.
- El volumen se redondea hacia abajo al paso del broker:

| Lote | 75% exacto | Se cierra | Queda |
|---|---|---|---|
| 0.10 | 0.075 | **0.07** (70%) | 0.03 |
| 0.05 | 0.0375 | **0.03** (60%) | 0.02 |
| 0.01 | — | no se puede partir: solo BE | 0.01 |

La venta (roja-verde-roja) es el espejo: Sell Limit en el **mínimo** de la vela media y SL en su máximo.

### Sesión de 8:00 a 11:00 de Nueva York

El EA convierte la hora del servidor a UTC y luego a Nueva York, con el horario de verano de EE. UU.
(del 2º domingo de marzo al 1er domingo de noviembre).
Vantage y XM usan GMT+2 en invierno y GMT+3 en verano, así que el servidor va 7 horas por delante de NY:

| Fecha | NY | UTC | Servidor (gráfico) |
|---|---|---|---|
| Hoy, 7 nov 2026 (EST) | 08:00 | 13:00 | **15:00** |
| Julio (EDT) | 08:00 | 12:00 | **15:00** |

- Al arrancar en vivo, el EA compara la configuración con la hora real del broker y avisa si no coincide.
- También escribe en el log a qué hora del gráfico equivale la ventana de hoy.
- La conversión es manual (por reglas) para que funcione igual en el backtest, donde `TimeGMT()` no sirve.

---

## 3. Parámetros principales

| Grupo | Parámetro | Valor por defecto | Para qué sirve |
|---|---|---|---|
| Lote | Cómo calcular el lote | Lote fijo 0.10 | También admite riesgo fijo en $ o en % (recomendado, ver §4) |
| Patrón | Rango mínimo / máximo de la vela media | 60 / 0 (sin máximo) | El máximo sirve para quitar velas gigantes |
| Patrón | Adelantar entrada / colchón del SL | 0 / 0 pips | Ajustes finos |
| CRT | Exigir barrido / cancelar al X% | sí / 50% | Filtro CRT |
| CRT | Rango de referencia | vela media | O la vela 1 (vela CRT) |
| Gestión | TP1 R / parcial al % / % a cerrar / TP final R | 1.0 / 90 / 75 / 2.0 | Tu gestión actual |
| Sesión | Inicio y fin en hora de NY | 08:00–11:00 | Ventana de operación |
| Sesión | GMT del servidor en invierno / regla de horario de verano | 2 / EE. UU. | Vantage y XM |
| Protección | Spread máx / entradas por día / pérdida diaria máx | 5 pips / 3 / 0 (apagado) | Pon la pérdida diaria por debajo del límite de la prop firm |

---

## 4. Por qué pierde el TN (tarea 2) y qué probar

**Matemática de tu gestión (en R):**

- SL completo: **−1R**.
- Parcial y luego BE: 0.75 × 0.9 = **+0.675R**.
- Parcial y luego TP final: 0.675 + 0.25 × 2 = **+1.175R**.

Casi todas las "ganadoras" valen 0.675R y cada perdedora vale 1R completo. Además, con **lote fijo** las velas grandes arriesgan más dinero.
Tus números lo confirman: ganancia media 18.33 vs pérdida media 39.19 (proporción 0.47).
Con esa proporción necesitas **68%** de aciertos solo para quedar en cero, y tienes 57%.

**Ojo con el reporte de MT5:** cuenta cada cierre parcial como una operación aparte, y eso distorsiona el win rate y los promedios.
Por eso el EA imprime al final sus propias estadísticas **por operación completa**:

- cuántas operaciones fueron SL completo, Parcial+BE y Parcial+TP;
- la expectativa en R;
- el **SL medio de ganadoras vs perdedoras**: si las perdedoras tienen SL más grande, se confirma el problema del lote fijo.

---

## 5. Backtest (tarea 3): al menos 200 operaciones, meta PF > 1.3

1. Probador de estrategias → XAUUSD, M5, modelado **"Cada tick basado en ticks reales"**, de 2 a 3 años.
2. Primera corrida con los valores por defecto (línea base). Lee el bloque `STATS` al final del Diario.
3. Optimización con **"Criterio personalizado máx"**. `OnTester` devuelve el factor de beneficio por operación completa, y **0 si hay menos de 200 operaciones**.
4. Variables que sugiero optimizar:

| Variable | Valores a probar |
|---|---|
| Cómo calcular el lote | Riesgo en dinero (iguala el riesgo de cada operación) |
| Rango máximo de la vela media | 0, 120, 150, 200 pips |
| Cerrar parcial al X% del TP1 | 90, 100 |
| % del lote a cerrar | 50, 75 |
| TP1 en R | 1.0, 1.5 |
| TP final en R | 2.0, 3.0 |
| Cancelar si el precio avanza X% del rango | 0, 50, 100 |

5. Para optimizaciones largas pon el nivel de registro en "Solo errores", así el Diario no se llena.
6. Valida **fuera de muestra**: optimiza con 2024-2025 y comprueba en 2026 sin cambiar nada.

---

## 6. VPS (tarea 4)

- **Logs:** en el Diario de Expertos y en un archivo diario `MQL5/Files/TN_BOT/XAUUSD_150200_AAAA.MM.DD.log`. Cada línea lleva la hora del servidor y la de NY.
  Se registra: señal detectada y por qué se descartó, orden colocada (entrada, SL, TP, riesgo en $), llenado, parcial, BE, cierre y su motivo.
- **Latido** cada 60 minutos: conexión, ping, spread, órdenes y P/L del día.
- **Reconexión:** detecta la desconexión y la reconexión, registra cuánto duró y resincroniza órdenes y posiciones.
- **Reintentos:** hasta 3 intentos ante errores temporales (requote, timeout, sin conexión). Si el broker rechaza el tipo de llenado, prueba otro.
- **Sin memoria frágil:** el SL original y el volumen inicial se leen del historial del broker. Si el VPS se reinicia a mitad de una operación, el parcial y el BE se siguen gestionando bien.
- **Sin duplicados:** no coloca dos órdenes en la misma vela tras un reinicio, y descarta señales tardías (más de media vela de retraso).
- **Panel en el gráfico:** conexión, hora del servidor y de NY, estado de la ventana, spread, pendiente, posición y última señal.

---

## 7. Decisiones que tomé por ti (confírmalas o cámbialas en los parámetros)

1. **Entrada en compra** en el **máximo** de la vela media roja, con SL en su mínimo. En venta es el espejo.
2. **"50% del rango" del CRT** = el precio se aleja de la entrada el 50% del rango de la vela media, hacia el objetivo, sin llenar la orden.
   La otra interpretación (50% de la vela 1) está en el parámetro "Rango de referencia".
3. **Barrido CRT:** la vela media rompe el mínimo (compra) o el máximo (venta) de la vela 1.
4. **Ventana NY:** la vela 3 debe cerrar dentro de la ventana. A las 11:00 se cancelan las pendientes y las posiciones abiertas se siguen gestionando.
5. Una sola operación a la vez y máximo 3 entradas por día.
6. **Parcial redondeado hacia abajo** (0.10 → cierra 0.07).
