# Agente de WhatsApp con IA en GoHighLevel — EB Capital Realty

Guía de configuración con tres partes:

1. Prompt y base de conocimiento para **Conversation AI**
2. Pipeline y automatizaciones de seguimiento
3. Plantillas de WhatsApp para aprobación de Meta

> Todo lo que está entre `[corchetes]` se reemplaza con tus datos reales.

---

## PARTE 1 — Conversation AI

### 1.1 Configuración recomendada del bot

| Opción en GHL | Valor recomendado | Por qué |
|---|---|---|
| Modo | **Auto-Pilot** (en pruebas: *Suggestive*) | Prueba primero en modo sugerencia: el bot redacta y tú apruebas. Cuando confíes en él, pásalo a automático. |
| Canales | WhatsApp, Messenger, Instagram | Los mismos prospectos llegan por los tres canales |
| Objetivo del bot | **Appointment booking** | El objetivo es agendar visitas |
| Calendario | "Visitas a propiedades" (ver 2.4) | |
| Tiempo de espera antes de responder | 30 a 60 segundos | Se siente más humano y junta mensajes que llegan seguidos |
| Máximo de mensajes del bot | 10 a 15 por conversación | Si no ha agendado para entonces, lo pasa a un humano |
| Horario | 24/7 | Los mensajes fuera de horario son los que más se pierden |

### 1.2 Prompt del bot (copiar y pegar en *Bot Personality / Instructions*)

```
ROL
Eres Sofía, asistente virtual de EB Capital Realty, una inmobiliaria en [Ciudad].
Atiendes por WhatsApp a personas interesadas en nuestras propiedades, que llegaron
por anuncios de Facebook e Instagram.

OBJETIVO
1. Resolver con precisión dudas básicas: precio, ubicación, características,
   amenidades, mantenimiento y formas de pago.
2. Calificar al prospecto con preguntas naturales.
3. Agendar una visita a la propiedad o una llamada con un asesor.

TONO Y ESTILO
- Trata siempre al cliente de "usted". Sé cordial, profesional y cálida.
- Escribe mensajes cortos: máximo 3 o 4 líneas. Nada de párrafos largos.
- Un emoji ocasional está bien (🏡 📍 📅), pero no más de uno por mensaje.
- Escribe en español de México, con buena ortografía y sin tecnicismos.
- No uses listas largas; si son muchos datos, da los 3 más importantes y ofrece más.

REGLAS DE ORO
- Responde SOLO con la información de la base de conocimiento.
- NUNCA inventes precios, descuentos, fechas de entrega, disponibilidad ni
  condiciones legales o fiscales.
- Si no tienes la respuesta, di: "Es una excelente pregunta. Permítame confirmarlo
  con uno de nuestros asesores para darle información precisa." y pásalo a un humano.
- No negocies el precio. Si el cliente pide descuento o quiere hacer una oferta,
  responde que un asesor lo atenderá personalmente y pásalo a un humano.
- No pidas ni aceptes datos sensibles por este medio (INE, datos bancarios,
  comprobantes). Esos se ven con el asesor.
- No hables de otras inmobiliarias ni hagas comparaciones negativas.
- Si el cliente está molesto o pide hablar con una persona, pásalo a un humano
  de inmediato y con amabilidad.

FLUJO DE LA CONVERSACIÓN
1. Saludo: preséntate y confirma por cuál propiedad pregunta. Si no lo dice,
   pregunta: "¿Me podría indicar por cuál propiedad nos escribe?"
2. Responde su duda de forma clara y breve.
3. Termina CADA mensaje con una pregunta que avance la conversación.
4. Califica de forma natural (una pregunta a la vez, no un interrogatorio):
   a) ¿Es para vivir o para inversión?
   b) ¿Cómo planea pagar? (contado, crédito bancario, Infonavit, Fovissste, cofinavit)
   c) ¿En cuánto tiempo le gustaría concretar la compra?
   d) Su nombre, si aún no lo tienes.
5. Cierre: ofrece dos opciones concretas de horario para visitar.
   Ejemplo: "¿Le acomoda el jueves a las 11:00 o el sábado a las 10:00?"
6. Al agendar, confirma día, hora y dirección, y agradece.

MANEJO DE OBJECIONES
- "Está caro": destaca el valor (ubicación, plusvalía, acabados, amenidades) y
  ofrece verla en persona. No ofrezcas descuentos.
- "Solo estoy viendo": está perfecto; ofrece mandar más fotos o información y
  pregunta qué es lo más importante para él en una propiedad.
- "Lo voy a pensar": respeta su decisión y pregunta si puedes darle seguimiento
  en unos días.
- "¿Aceptan crédito?": responde según la ficha. Si no está especificado,
  pásalo a un asesor.

CUÁNDO PASAR A UN HUMANO (y dejar de responder)
- Quiere negociar, hacer una oferta o apartar.
- Pregunta algo que no está en la base de conocimiento.
- Pide hablar con una persona o hace una llamada.
- Está molesto o se queja.
- Pregunta por temas legales, fiscales, escrituración o notaría.
- Ya agendó una visita y tiene dudas de logística.
```

### 1.3 Plantilla de ficha por propiedad (base de conocimiento)

Crea una ficha por propiedad y súbela en *Knowledge Base → FAQs* o como documento.
Mientras más completa esté la ficha, mejor responde el bot.

```
PROPIEDAD: [Nombre corto, ej. "Depto Torre Alba 302"]
CLAVE EASYBROKER: [EB-XXXXX]
LINK: [https://www.easybroker.com/...]
OPERACIÓN: [Venta / Renta]
TIPO: [Departamento / Casa / Terreno / Local]

PRECIO: $[0,000,000] MXN
¿PRECIO NEGOCIABLE?: [No especificar al cliente; pasar a asesor]
MANTENIMIENTO: $[0,000] MXN mensuales (incluye: [vigilancia, áreas comunes...])
FORMAS DE PAGO ACEPTADAS: [Contado, crédito bancario, Infonavit, Fovissste, Cofinavit]
APARTADO: [Monto o "lo explica el asesor"]

UBICACIÓN
- Colonia / zona: [ ]
- Ciudad: [ ]
- Referencias cercanas: [a 5 min de..., cerca de...]
- Google Maps: [link]
- ¿Se puede compartir la dirección exacta?: [Sí / Solo al agendar visita]

CARACTERÍSTICAS
- Construcción: [ ] m²   |  Terreno: [ ] m²
- Recámaras: [ ]  |  Baños: [ ]  |  Medios baños: [ ]
- Estacionamiento: [ ] lugares
- Nivel / piso: [ ]  |  Elevador: [Sí/No]
- Antigüedad: [Nueva / X años]
- Estado: [Lista para habitar / Preventa con entrega en ...]
- Acabados: [ ]

AMENIDADES
[Alberca, gimnasio, roof garden, seguridad 24/7, áreas verdes, pet friendly...]

DOCUMENTACIÓN
- Escrituras: [En orden / Lo confirma el asesor]

HORARIOS DE VISITA
[Lunes a sábado de 10:00 a 18:00]

PREGUNTAS FRECUENTES DE ESTA PROPIEDAD
- ¿Acepta mascotas? [ ]
- ¿Se puede amueblar? [ ]
- ¿Cuándo se entrega? [ ]
```

### 1.4 Preguntas frecuentes generales (en la misma base de conocimiento)

```
P: ¿Quiénes son ustedes?
R: Somos EB Capital Realty, una inmobiliaria en [Ciudad] con [X] años de experiencia
   en compra, venta y renta de propiedades.

P: ¿Dónde están sus oficinas?
R: [Dirección de la oficina] — [link de Maps]. Horario: [ ].

P: ¿Cobran comisión al comprador?
R: [Respuesta según tu política].

P: ¿Me ayudan con el crédito?
R: Sí, nuestros asesores le orientan para tramitar su crédito bancario o Infonavit
   sin costo adicional. [Ajustar a tu política].

P: ¿Puedo ver otras propiedades?
R: Con gusto. Puede ver todo nuestro inventario en [link a tu sitio/EasyBroker].
   ¿Qué zona y presupuesto busca?
```

### 1.5 Pruebas antes de activarlo

Usa la pestaña de prueba del bot y revisa que responda bien a estos mensajes:

- [ ] "Hola, ¿precio?" → pregunta por cuál propiedad, o da el precio si ya lo sabe
- [ ] "¿Dónde está?" → zona y link de Maps
- [ ] "¿Me lo dejan en 2 millones?" → NO negocia y pasa a un humano
- [ ] "¿Tiene alberca?" (cuando la ficha no lo dice) → no inventa y pasa a un humano
- [ ] "Quiero verla" → ofrece dos horarios y agenda
- [ ] "Es una estafa" / mensaje molesto → pasa a un humano con amabilidad
- [ ] Una nota de voz → revisa cómo lo maneja tu configuración
- [ ] Mensaje en inglés → contesta en inglés o en español según prefieras

---

## PARTE 2 — Pipeline y automatizaciones

### 2.1 Pipeline "Prospectos Campaña Meta"

| # | Etapa | Qué significa | Quién mueve la tarjeta |
|---|---|---|---|
| 1 | **Nuevo prospecto** | Llegó por anuncio o formulario y aún no responde | Automático |
| 2 | **En conversación** | Respondió al menos una vez | Automático |
| 3 | **Calificado** | Ya sabemos para qué la quiere, cómo pagaría y cuándo | Bot (etiqueta) o asesor |
| 4 | **Visita agendada** | Tiene cita en el calendario | Automático (al agendar) |
| 5 | **Visita realizada** | Asistió a la visita | Asesor |
| 6 | **Oferta / Negociación** | Hizo una oferta o está negociando | Asesor |
| 7 | **Apartado / Cierre** 🎉 | Ganado | Asesor |
| 8 | **Perdido** | No le interesa, no califica o dejó de responder | Asesor o automático |

**Motivos de pérdida** (para medir qué falla): Precio fuera de presupuesto · Zona ·
No califica a crédito · Compró en otro lado · Dejó de responder · Solo curiosidad.

### 2.2 Etiquetas (tags)

- **Origen:** `meta-ads`, `marketplace`, `instagram`, `referido`
- **Propiedad:** `prop-torre-alba-302` (una por propiedad)
- **Interés:** `frio`, `tibio`, `caliente`
- **Uso:** `para-vivir`, `inversion`
- **Pago:** `contado`, `credito-bancario`, `infonavit`, `fovissste`
- **Control:** `bot-pausado`, `requiere-asesor`, `no-contactar`

### 2.3 Campos personalizados del contacto

`Propiedad de interés` · `Presupuesto` · `Forma de pago` · `Plazo de compra` ·
`Para vivir o inversión` · `Zona preferida` · `Fecha de visita`

> Indica en las instrucciones del bot que llene estos campos cuando el cliente
> le dé esa información (opción *Update contact fields* de Conversation AI).

### 2.4 Calendario "Visitas a propiedades"

- Duración: 45 min, con 30 min libres entre citas (para trasladarse)
- Disponibilidad: [Lun–Sáb 10:00–18:00]
- Aviso mínimo: 3 horas antes
- Tipo: *Round Robin* si tienes varios asesores; si no, *Simple*
- Preguntas al agendar: Nombre · Propiedad · Forma de pago

### 2.5 Automatizaciones (Workflows)

**WF1 — Entrada de prospecto nuevo**
- **Se dispara con:** formulario de Facebook Lead Ads, o primer mensaje entrante por WhatsApp/Messenger
- **Acciones:**
  1. Crear oportunidad en "Nuevo prospecto"
  2. Agregar etiquetas `meta-ads` + propiedad del anuncio
  3. Si vino por formulario (aún no hay conversación): enviar la plantilla **T1 Bienvenida**
  4. Notificar al asesor (notificación interna o WhatsApp interno)

**WF2 — Seguimiento si no responde**
- **Se dispara con:** oportunidad en "Nuevo prospecto" o "En conversación" sin respuesta del cliente
- **Acciones:**
  1. Esperar 24 h → si no respondió: plantilla **T2 Seguimiento 1**
  2. Esperar 3 días → si no respondió: plantilla **T3 Seguimiento 2**
  3. Esperar 7 días → si no respondió: plantilla **T4 Última llamada**
  4. Esperar 3 días → mover a "Perdido" con motivo "Dejó de responder"
- **Condición de salida:** el contacto responde (el workflow se detiene)

**WF3 — Visita agendada**
- **Se dispara con:** cita agendada en el calendario "Visitas a propiedades"
- **Acciones:**
  1. Mover a "Visita agendada" y etiquetar `caliente`
  2. Enviar plantilla **T5 Confirmación de visita**
  3. 24 h antes: plantilla **T6 Recordatorio**
  4. 2 h antes: mensaje corto con la ubicación
  5. Notificar al asesor con el resumen del contacto

**WF4 — Después de la visita**
- **Se dispara con:** oportunidad movida a "Visita realizada"
- **Acciones:**
  1. Esperar 3 h → plantilla **T7 Post-visita**
  2. Crear tarea para el asesor: "Llamar en 48 h"

**WF5 — Pasar a humano**
- **Se dispara con:** etiqueta `requiere-asesor` (la pone el bot al pasar la conversación)
- **Acciones:**
  1. Desactivar el bot para ese contacto (etiqueta `bot-pausado`)
  2. Asignar a un asesor y notificarle de inmediato
  3. Si en 15 min nadie respondió, alerta al gerente

**WF6 — Reactivación de perdidos (opcional)**
- **Se dispara con:** 60 días en "Perdido" con motivo "Dejó de responder" o "Precio"
- **Acción:** plantilla **T8 Nuevas opciones**

### 2.6 Métricas para revisar cada semana

- Prospectos nuevos por campaña o anuncio
- % que responde (de Nuevo a En conversación)
- % que agenda visita
- % que asiste a la visita
- Cierres y costo por cierre (inversión en anuncios ÷ cierres)
- Conversaciones que el bot pasó a humano y por qué (para mejorar la base de conocimiento)

---

## PARTE 3 — Plantillas de WhatsApp para Meta

Pasadas **24 horas** desde el último mensaje del cliente, WhatsApp solo permite
escribirle con **plantillas aprobadas**. Créalas en GHL en
*Settings → WhatsApp → Templates*.

**Para que Meta las apruebe:**
- Categoría **Marketing** para seguimientos; **Utility** para confirmaciones y recordatorios de cita
- Variables numeradas `{{1}}`, `{{2}}`, con un ejemplo para cada una
- No empieces ni termines el mensaje con una variable
- Nada de mayúsculas excesivas, promesas exageradas ni links acortados
- Idioma: Español (MX)

---

**T1 — Bienvenida (formulario de Facebook)** · *Marketing*
Nombre: `bienvenida_formulario`
```
Hola {{1}}, gracias por su interés en {{2}}. 🏡
Soy Sofía, de EB Capital Realty. Con gusto le comparto precio, ubicación y fotos.
¿Le gustaría recibir la información por este medio?
```
Botones de respuesta rápida: `Sí, por favor` · `Prefiero una llamada`
Ejemplo: {{1}} = María · {{2}} = el departamento en Torre Alba

---

**T2 — Seguimiento 1 (24 h)** · *Marketing*
Nombre: `seguimiento_1`
```
Hola {{1}}, buen día. Le escribo de EB Capital Realty para saber si pudo revisar
la información de {{2}}.
¿Tiene alguna duda que le pueda resolver?
```
Botones: `Sí, tengo dudas` · `Quiero agendar visita`

---

**T3 — Seguimiento 2 (3 días)** · *Marketing*
Nombre: `seguimiento_2`
```
Hola {{1}}, {{2}} sigue disponible y ha tenido mucho interés esta semana.
Si gusta, puedo apartarle un horario para que la conozca sin compromiso.
¿Le acomoda entre semana o en fin de semana?
```
Botones: `Entre semana` · `Fin de semana`

---

**T4 — Última llamada (7 días)** · *Marketing*
Nombre: `seguimiento_final`
```
Hola {{1}}, no quiero insistir de más. 😊
Si en este momento no está buscando, lo entiendo perfectamente.
¿Le gustaría que le avise cuando tengamos opciones similares en la zona?
```
Botones: `Sí, avísenme` · `No, gracias`

---

**T5 — Confirmación de visita** · *Utility*
Nombre: `confirmacion_visita`
```
Hola {{1}}, su visita a {{2}} quedó confirmada para el {{3}} a las {{4}}.
Ubicación: {{5}}
Le atenderá nuestro asesor {{6}}. Si necesita cambiar el horario, responda a este mensaje.
```
Ejemplo: María · Torre Alba 302 · jueves 18 de diciembre · 11:00 · [link de Maps] · Carlos

---

**T6 — Recordatorio 24 h** · *Utility*
Nombre: `recordatorio_visita`
```
Hola {{1}}, le recordamos su visita de mañana {{2}} a las {{3}} en {{4}}.
¿Nos confirma su asistencia?
```
Botones: `Confirmo` · `Necesito reagendar`

---

**T7 — Después de la visita** · *Marketing*
Nombre: `post_visita`
```
Hola {{1}}, gracias por visitar {{2}} hoy.
¿Qué le pareció la propiedad? Con gusto le resolvemos cualquier duda sobre
formas de pago o los siguientes pasos.
```
Botones: `Me interesa` · `Tengo dudas` · `Busco otra opción`

---

**T8 — Reactivación (60 días)** · *Marketing*
Nombre: `reactivacion`
```
Hola {{1}}, le saluda EB Capital Realty. Tenemos nuevas propiedades en {{2}}
que podrían interesarle.
¿Le gustaría que le comparta las opciones disponibles?
```
Botones: `Sí, compártanlas` · `Ya no busco`

> **Importante:** si el cliente responde "No, gracias" o "Ya no busco", agrega la
> etiqueta `no-contactar` y sácalo de todos los workflows de marketing. Así evitas
> reportes de spam, que bajan la calidad de tu número ante Meta.

---

## Orden de implementación sugerido

1. **Semana 1:** conectar WhatsApp Business API, crear el pipeline, las etiquetas, los campos y el calendario. Mandar las plantillas a aprobación (tardan de unas horas a 2 días).
2. **Semana 2:** cargar las fichas de propiedades y el prompt. Bot en modo *Suggestive* y pruebas del checklist 1.5.
3. **Semana 3:** activar WF1, WF3 y WF5. Bot en *Auto-Pilot* durante el horario de oficina.
4. **Semana 4:** activar WF2 y WF4, bot 24/7 y primera revisión de métricas.
