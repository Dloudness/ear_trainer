# Ear Trainer: estado del proyecto

**Última sesión:** 30 de diciembre de 2026, en la casa (ffmpeg instalado en los dos computadores).

## >>> PARA ARRANCAR LA PRÓXIMA VEZ <<<

**Sesión del 30 de diciembre (casa): un solo play en ecualización.**

- **Pedido del dueño:** le gustó cómo se escucha el cambio en el video, en un solo play, sin versión A y B. Ahora EQ Inicial, Filtros, Shelves, Resonancias y Problemas suenan así: original, entra el ajuste, vuelve el original. Debajo del play se lee "Original" / "Con el cambio" (`tags.change`, `Exercise.changeLabelAt`).
- **EQ Inicial nuevo** (`tools/generate_eq_initial.dart`, ids EQ_CHANGE_*, 20 ejercicios; antes 8): "¿Qué cambió?" con corte de graves, corte de agudos, resonancia en medios o resonancia en agudos. Diez sonidos, dos ejercicios cada uno. Gratis sin cuenta: 6; el resto con cuenta. El A/B viejo (EQ_01 a 05, EQ_INIT_*) sigue en el código, sin mostrarse.
- **Opciones y niveles, pedidos por el dueño:** Básico nombra el ajuste y la zona; Intermedio de Filtros y Resonancias mezcla cortes y resonancias con su frecuencia ("Resonancia en 500 Hz", "Corte de agudos desde 4 kHz"); Profesional de Resonancias es sutil: +6, +3 y +2 dB (cuanto más suave, más ancha y con frecuencias más separadas). Profesional de Filtros, Shelves y Problemas no cambió.
- **Música para EQ, requisito:** el fragmento debe tener nivel parejo. `music_attention_competing_01` se quitó de Filtros y Shelves porque sube 7 dB sola justo cuando entra el cambio; la reemplaza un fragmento de `music_epic_strings_01`. Las canciones nuevas del dueño se agregan en `sources` (generate_filters.dart) y en los materiales de generate_eq_practice.dart y generate_eq_initial.dart.
- **Ruido rosa no cambió:** ya pasaba de limpio a ecualizado y vuelve en los niveles 1 y 2.
- **Subido a GitHub y publicado en la web.** Falta que el dueño escuche, sobre todo las resonancias de +2 y +3 dB.

**Sesión del 30 de diciembre (casa): voces en inglés y primer video.**

- **App bilingüe: se espera** a tener más avanzadas las grabaciones y revisados los textos en español (unos 1.280 textos de ejercicios y 530 de menús). Después, versión en inglés del video.
- **Voces en inglés descargadas** del corpus VCTK (CC BY 4.0, uso comercial con crédito): `voz_en_mujer1_vctk`, `voz_en_mujer2_vctk`, `voz_en_hombre1_vctk` y `voz_en_hombre2_vctk` en `audio_masters/recordings`. Textos, crédito obligatorio y para qué sirven: `voz_en_vctk.txt`. Se arman con `tools/build_vctk_voices.mjs`. **Ya integradas** (aprobado por el dueño) en Resonancias, Problemas de voz y ¿Natural o comprimida?: seis personas se reparten los mismos ejercicios (1.722 en total) y ninguna pasa del 17 % de una práctica. El crédito obligatorio está en la app: Home > Créditos (`credits_screen.dart`).
- **Regla de idiomas (aprobada):** se mezclan para todos donde solo se juzga el sonido (esas tres prácticas); donde el diálogo importa (¿Qué ajustarías en esta toma?, ¿Se nota el corte?), la voz va en el idioma del usuario. Hay una prueba que lo vigila.
- **Falta:** que el dueño escuche las voces nuevas en los ejercicios; subir a GitHub y publicar en la web.
- **Ojo en la casa:** `audio_masters/sound_design/take` tiene maestros viejos (no van en git) y `compress_audio` los convierte de nuevo: borrar los `.m4a` sin usar que aparezcan en `assets/sound_design/take` antes del commit.
- **Primer video vertical** (28 s): `marketing/video_01/lupa_sonora_01.mp4`; se rehace con `mix.mjs` y `render.mjs` de esa carpeta. Falta que el dueño lo escuche y confirme los derechos de la salsa en redes.

**Sesión del 30 de diciembre (estudio): primera voz de mujer y regla contra la repetición.**

- **Voz de mujer 1** (DJI, ecualizada por el dueño, autorización firmada según el dueño): `voz_mujer1_dji_10cm`, `_hall` y `_escalera` en `audio_masters/recordings`. Sin ecualizar, con ganancia fija: `_10cm_noeq` y `_50cm_noeq`. La de 10 cm ecualizada trae además una compresión leve (medida), así que "¿Natural o comprimida?" y "¿Cerca o lejos?" usan las `_noeq`. La de 20 cm y las salas sin EQ están solo en `E:/ear_trainer_grabaciones/recordings` del estudio.
- **Reparto, sin aumentar ejercicios (1.722):** la toma se turna entre tres personas; la mitad de los cambios de sala, y la mitad de la voz en Resonancias y Problemas, son con ella; en "¿Natural o comprimida?" reemplaza la voz a 30 cm; en "¿Cerca o lejos?" Básico, 6 ejercicios propios (10 cm o medio metro).
- **Regla en la app** (`NoRepeatPicker`): elige primero la voz o canción que lleva más tiempo sin sonar, en todas las prácticas. Con tres voces todavía no se logran 4 ejercicios de separación.
- **Nombres de audio de Diseño sonoro:** ahora salen del contenido del audio. Si el sonido cambia, cambia el nombre, y el navegador no toca el viejo con la respuesta nueva.
- **Falta:** que el dueño escuche los cortes nuevos y la distancia; publicar en la web. El texto que lee está en `audio_masters/recordings/voz_mujer1.txt`.

**Sesión del 9 de diciembre (estudio y casa): grabaciones nuevas y plan contra la repetición.**

- **Grabado y ya en la app** (estudio): ambientes de parque, obra y río; voz con DJI en cuarto, hall y escalera; roce de ropa; lavadora. Nevera y zumbido de lámpara salen de librerías comerciales (`audio_masters/recordings/lib_*`, fuera de git: ver `lib_LEEME.txt`; para rehacer "¿Qué ajustarías en esta toma?" en otro computador hay que copiarlos a mano). Diseño sonoro quedó en 262 ejercicios.
- **Auditoría en la casa:** todos los audios del catálogo existen, `flutter analyze` sin problemas, 44 pruebas bien, y la web ya tiene los ejercicios nuevos.
- **El problema que vio el dueño:** salen 4 ejercicios seguidos con la misma voz y la app parece tener poco contenido. Hay muchos ejercicios, pero salen de pocas grabaciones:

| Práctica | Grabación que más pesa | Proporción |
|---|---|---|
| ¿Se nota el corte? | Narración de Diego (31 s, un solo texto) | 87 % |
| ¿Cerca o lejos? | Narración de Diego | 81 % |
| ¿Qué ajustarías en esta toma? | Narración de Diego (el resto, la narración corta de 8 s) | 61 % |
| ¿Natural o comprimida? | Narración de Diego | 59 % |
| Filtros y Shelves (116) | Salsa y `music_attention_competing_01` | 50 % cada una |
| Resonancias y Problemas | `voice_narration_01` y `guitar_acoustic_01` | 50 % cada una |
| ¿Qué ambiente es? | 11 grabaciones, máximo 4 ejercicios cada una | Bien |

- **Decisión del dueño (9 dic):** entre dos apariciones de la misma voz o canción deben pasar al menos 3 o 4 ejercicios con otros sonidos; el mismo criterio (por ejemplo, pasa altos exagerado) se repite con otra voz u otra canción. Meta: ninguna grabación por encima del 20-25 % de una práctica, o sea unas 6 voces y unas 10 canciones. **La regla en la app (que el selector no repita la misma grabación en 4 ejercicios) se hace DESPUÉS de grabar**, junto con rehacer los ejercicios repartidos entre todas las fuentes (no hacer más ejercicios, repartirlos).
- **Pendiente por grabar** (detalle completo, textos y nombres de archivo en `docs/LISTA_DE_GRABACION.html`; versión publicada: https://claude.ai/artifact/FZ4dmf4yGx67rWmFZLK45j):
  1. **Música para ecualización (lo primero, no depende de nadie):** 8 canciones de los proyectos del dueño, antes del máster y sin limitador, 20-30 s del coro, sin fades, en WAV: salsa, urbano, rock o pop, electrónica, balada, música colombiana, jazz o bossa, hip hop. Si existe, también la versión masterizada del mismo tramo.
  2. **Voces: cuatro personas** (dos mujeres, un hombre grave o mayor, una persona joven), cada una con autorización firmada. Por persona: A) condensador a 20 cm y DJI en solapa a la vez, tres textos; B) DJI fijo a 5 cm, 30 cm y 1 m; C) DJI en sala con eco más 30 s de fondo. Hay 8 textos en la lista y cada persona lee los suyos.
  3. **Instrumentos solos** (stems sirven): piano, bajo, voz cantada, guitarra eléctrica, batería, percusión, otra acústica.
  4. **Música para imagen** debajo de la voz: tensión, emoción, acción y pódcast (hoy son 4 piezas de cuerdas parecidas).
  5. Menos urgente: objetos a distancias, baño o cocina con baldosa, versión cruda de hall y escalera (vienen ecualizadas), nevera y lámpara propias, ventilador, computador, tráfico, y los ambientes que faltan.
- **Autorización de voz:** el dueño la ve como lo más difícil. Quien presta la voz debe firmar: uso en la app, web y publicidad; que se puede editar y procesar; cesión de derechos patrimoniales; pago o gratuidad; tratamiento de datos personales; padres si es menor. Modelo redactado el 9 dic (borrador, no asesoría legal): https://claude.ai/artifact/6PE7mXvk4Fmi6ZgzsXvEYR. Incluye usos, procesamiento a propósito, prohibición de clonar la voz con IA sin permiso aparte, cesión exclusiva, territorio y años (la ley limita a 5 años y al país si no se dice), pago o gratuidad, créditos, datos personales, retiro de la voz y anexo de archivos. Pendiente: que el dueño decida la duración y un abogado lo revise una vez. Las autorizaciones firmadas se guardan fuera del repositorio (es público).
- **Las casillas de la lista** se guardan solo en el navegador donde se marcan. Lo ya grabado se marca en el archivo mismo (cuarto campo "hecho"): al grabar algo, avisarle a Claude para actualizar la lista y volver a publicarla.

**Sesión del 7 de diciembre (casa): ajustes tras usar la app.**

- **Acordes** igualados a -25 LUFS.
- **"¿Qué ajustarías en esta toma?"** une la toma y la mezcla: 107 ejercicios en tres niveles, con respuestas engañosas. Zumbidos y chillidos mucho más bajos en Profesional y con la frecuencia correcta.
- **Pantalla de respuesta:** lo correcto en verde con check y lo incorrecto en rojo con X.
- **Avisos flotantes** entre la respuesta y el resultado (acierto, racha, ya casi, nivel completo), en todos los ejercicios.
- **Acordes con tres niveles:** Básico (mayores y menores) gratis; inversiones y séptimas, Premium.
- **Referencia de intervalos:** botón "Volver al ejercicio", y "Repasar la referencia" ya no queda fijo al bajar.
- **Desbloqueo por avance** en las tres secciones: lo siguiente se ve sombreado; con Premium todo está abierto.
- **Falta:**
  - Acordes con novena y treceava (Premium): todavía no hay audios.
  - Que el dueño escuche los tres niveles de la práctica unida.
  - Grabar el material de `docs/LISTA_DE_GRABACION.html` y ponerlo en `audio_masters/recordings` (ver la sesión del 9 de diciembre).
  - Con ese material: ampliar ambientes, cerca o lejos, compresión, corte y ecualización, y decidir qué queda gratis en "¿Natural o comprimida?" y "¿Se nota el corte?" (hoy es provisional).

**Sesión del 4 de diciembre (estudio): niveles de "¿Qué le pasa a esta toma?".**

- Ahora tiene **tres niveles** (Básico, Intermedio, Profesional) y 62 ejercicios (18, 21 y 23). Diseño sonoro queda en 204.
- **Toma limpia corregida:** ahora sale solo de voice_narration_01 (completa, primeras dos frases y últimas dos). La narración con condensador tiene un zumbido eléctrico real y leve (unos 120 Hz, se oye en las pausas): sus 4 frases sin procesar quedan como ejercicios de zumbido en Profesional.
  - **Básico:** problemas evidentes que se oyen en el altavoz del celular. Sin zumbido de 60 Hz, el retumbe va a 180-220 Hz, los ruidos quedan a 8-15 dB bajo la voz y la saturación es fuerte.
  - **Intermedio:** lo que había (ruidos a 14-27 dB bajo la voz, saturación media).
  - **Profesional:** ruidos a 21-32 dB bajo la voz, graves y agudos con solo 7-8 dB de cambio, saturación leve.
- Se desbloquea como las demás: 5 de las últimas 6. Toda la práctica sigue siendo Premium.
- **Falta:** que el dueño escuche los tres niveles, sobre todo que el Profesional no quede inaudible y que el Básico se oiga en su celular.

**Sesión del 1 y 2 de diciembre (casa): dónde escuchar, Diseño sonoro con parte gratis y la web.**

- **"¿Dónde vas a escuchar?":** se pregunta al inicio (onboarding u Home), una sola vez, con el aviso "ANTES DE EMPEZAR". Se cambia desde la etiqueta "Escuchando en" de cada sección.
  - Con altavoz del celular se omiten los ejercicios de graves profundos (por debajo de 250 Hz). Son solo unos 77 de 1.351.
  - Con altavoz aparece la invitación a usar audífonos o abrir la app en el computador.
- **Diseño sonoro deja de ser Premium entero:**
  - Gratis: 10 de "¿Qué ambiente es?", el Básico de "¿Cerca o lejos?" y 5 de "¿Qué ajustarías en esta mezcla?".
  - El resto es Premium, con candado por práctica.
  - Se quitó "Lluvia en el campo" (empezaba con viento).
- **Nombre:** **Lupa Sonora**, provisional. El dueño aún lo está pensando; el dominio lupasonora.com está libre.
  - Ya está en el título de la web y en el nombre al instalarla en el celular.
  - Falta cambiar "EAR TRAINER" dentro de la app.
- **Web en Hostinger:** `web/.htaccess` (tipos de archivo, HTTPS y versiones nuevas sin recargar).
  - Compilar con `flutter build web --release` y subir la carpeta `build/web`.
  - Plan: la app en `app.lupasonora.com` y, más adelante, la portada en `lupasonora.com`.
  - **Publicada el 2 de diciembre en un dominio temporal de Hostinger:** https://lawful-mediumorchid-octopus-39.hostingersite.com (sitio propio en la cuenta, aparte de diegoloudness.com). Cuando se compre lupasonora.com, se conecta a este mismo sitio.
  - **Para volver a publicar** tras un cambio: `flutter build web --release`, empaquetar `build/web` y pedirle a Claude que lo suba con el conector de Hostinger (la cuenta ya quedó conectada en los dos computadores: casa y estudio, desde el 4 de diciembre). El conector nuevo usa la operación `hosting_deploy` con el zip y `type: static`.
  - La pestaña del navegador todavía dice "Ear Trainer" (título dentro de la app, `lib/app.dart`): cambiarlo junto con los demás textos cuando el nombre sea definitivo.
- **Pendiente:**
  - Calentamiento vocal para cantantes, en una sección de herramientas.
  - Grabaciones de ambientes y ruidos (lista completa en la sección 0.7 de `docs/PLAN_DISENO_SONORO_Y_DINAMICA.md`, con cómo integrarlas).

**Sesión del 1 de diciembre: Diseño sonoro con las grabaciones del profesor.**

- **Grabaciones nuevas** (DJI, salvo la narración de condensador), copiadas en `audio_masters/recordings/`:
  - La misma narración con condensador de estudio y con DJI cerca, a 30 cm y a 1 m.
  - Room tone del extractor a 5 cm y a 1 m.
  - Lluvia sobre tejado, viento sin protector y reloj cerca y a 1 m.
  - Una voz natural y la misma voz aplastada por el limitador del DJI. **No distorsionó: el DJI la limitó.**
- **Diseño sonoro ahora tiene 167 ejercicios en 6 prácticas**, tras la primera prueba del profesor. Todos los audios se rehicieron con nombres que no delatan la respuesta.

  | Práctica | Ejercicios | Qué cambió |
  |---|---|---|
  | ¿Qué ambiente es? | 25 | Suma la lluvia sobre tejado (y aparece como opción tentadora de las otras lluvias) |
  | ¿Qué le pasa a esta toma? | 24 | Voz del profesor en frases distintas. Extractor, lluvia y **viento en el micrófono** reales. **Ruido eléctrico grave y agudo** (zumbido, chillido de 3 a 5 kHz y ruido de computador), siempre sobre la voz `voice_narration_01`. Distorsión en tres grados (leve, media y fuerte). Los graves ahora se oyen retumbantes y no opacos: los problemas de EQ conservan la ganancia de la toma limpia |
  | **¿Cerca o lejos?** (nueva) | 31 | Básico: cerca o lejos (voz y reloj). Intermedio: cerca, 30 cm o 1 m |
  | ¿Qué ajustarías en esta mezcla? | 21 | La voz cambia entre frases. Guía para ampliarla en `docs/PLAN_DISENO_SONORO_Y_DINAMICA.md`, sección 0.6 |
  | **¿Natural o comprimida?** (nueva) | 44 | Voz, **piano, guitarra y reloj**, con compresor por código y el limitador real del DJI. Tiene **referencia guiada** (natural, moderada y sobrecomprimida), en el botón "Escuchar la referencia" de la tarjeta |
  | **¿Se nota el corte?** (rehecha) | 22 | Room tone real. El fondo sigue, cambia de volumen, **desaparece** o aparece otro, o **cambia el micrófono** (condensador → DJI). El texto dice en qué segundo está el corte |

- **Reverberación: retirada.** No tenía un objetivo claro. Puede volver con salas reales ("¿dónde se grabó?").
- **Piano y guitarra para la compresión:** `tools/render_dynamic_phrases.dart E:/ear_trainer_grabaciones` arma frases con notas fuertes y suaves desde las notas grabadas, y las deja en `audio_masters/recordings/`.
- **Cambio de micrófono:** las lecturas con condensador y con DJI se alinean solas por su curva de volumen. Revisa al escucharlos que la frase continúe bien en los 4 ejercicios.
- **Descartado:** "¿Con qué micrófono se grabó?" como pregunta suelta. El condensador y el DJI miden casi igual en ruido, agudos y dinámica; en el corte sí se nota el cambio.
- **Falta:**
  - Probar en el Android.
  - Que el profesor revise las explicaciones de las prácticas nuevas.
  - La nevera (no llegó).

Antes de esto: **`docs/PLAN_DISENO_SONORO_Y_DINAMICA.md`, sección 0**, con lo que dijo el profesor al probar y qué grabar.

**Resumen de la noche del 25 de noviembre:**

- **Diseño sonoro, nivel Básico (Premium):** 95 ejercicios en 5 prácticas, generados con `tools/generate_sound_design.dart`. Están en GitHub (commit `4f13ba2`).

  | Práctica | Cómo quedó |
  |---|---|
  | Ambientes, la toma y la mezcla | Funcionan, pero **suenan iguales**: hay poco material, se memorizan rápido |
  | Reverberación | **No sonó en el Android** del profesor. En el computador sí suena: revisar |
  | Continuidad ("¿se pueden pegar estas tomas?") | **No se entendió**: rediseñar |

- **Audio en Android (versión web):** el reproductor ya no usa el AudioContext de `audioplayers`, que se suspendía. Ahora usa un elemento de audio simple. Ninguna orden puede bloquear el reproductor.
- **Dinámica:** salió de la app hasta tener ejercicios, y no será Premium.
- **Escena con video y paneo:** descartados.
- **El profesor va a grabar:**
  - Ruidos con los DJI: nevera, lavadora, bus, aire acondicionado.
  - Voces de varias personas.
  - Ambientes.
  - Salas.
  - Bancos de sonido con licencia que permita usarlos.

  La lista completa está en la sección 0.3 del plan.
- **Al abrir la app en el celular:** recargar la página, porque el navegador guarda la versión anterior.

## Sesión del 25 de noviembre (día)

- **Filtros:** explicaciones corregidas (corte por octavas, pendiente de 12 dB y corte por tercios con lo que se pierde en cada banda).
- **EQ Avanzado, tres prácticas nuevas** (`tools/generate_eq_practice.dart`, 152 ejercicios, 130 audios, 40 MB en `.m4a`):

| Práctica | Material | Básico | Intermedio | Profesional |
|---|---|---|---|---|
| Shelves (56) | salsa y música | ¿Qué cambió? (más/menos graves o agudos) | ¿Cuánto? ±3, ±6, ±9 dB | ¿En qué frecuencia está el shelf? |
| Resonancias (50) | voz y guitarra | ¿Graves, medios o agudos? | Frecuencia por octavas | Frecuencia por tercios |
| Problemas de voz y guitarra (46) | voz y guitarra | Dos problemas opuestos | Cuatro problemas | ¿En qué frecuencia está el exceso? |

  - Todo a **-24 LUFS** (un shelf de +9 dB superaba -1 dBFS a -23). Pico máximo: -1,9 dBFS.
  - Se midió cada audio contra su referencia: shelves y problemas dentro de 1 dB de lo esperado; resonancias de +12 dB, Q 8.
  - **Revisar:** las explicaciones, los nombres de los problemas ("embarrada", "encajonada", "nasal", "sibilante", "apagada", "delgada", "retumbante", "chillona") y los pares opuestos del nivel Básico los escribió Claude.
- **Intervalos:**
  - **Niveles nuevos:** Básico solo ascendentes (30 ejercicios); Intermedio ascendentes y descendentes (144); Profesional suma armónicos y compuestos (288).
  - **Referencia guiada:** una pista por nivel (18 s, 84 s y 2 min 42 s), que no suena hasta que el estudiante le da play. El nombre del intervalo que suena se ilumina. Los tiempos están en `assets/data/interval_reference.json`.
  - **Repaso:** en los ejercicios de Básico hay un botón "Repasar la referencia".
  - **Generador:** ya no vuelve a crear los audios que existen, así que cambiar los niveles no cambia lo que se escucha.
  - **Pendiente:** si el profesor graba su voz o un video explicando, se puede reemplazar o complementar la pista. Falta hacer lo mismo con la referencia del ruido rosa.
- **Cuidado con `compress_audio.dart` después de un `git pull`:** en esta sesión volvió a convertir unos 64 `.m4a` que no habían cambiado (por las fechas de los archivos). Se restauraron con git. Antes de hacer commit, revisa con `git status` que solo cambien los audios nuevos.

---

## 1. Cómo arrancar en el computador del estudio

Abre PowerShell en la carpeta del proyecto y ejecuta, en este orden:

1. Traer lo último de GitHub:
   ```powershell
   git pull
   ```
2. Instalar ffmpeg. Es la herramienta que comprime los audios y solo se instala una vez por computador:
   ```powershell
   winget install --id Gyan.FFmpeg -e --source winget
   ```
   Después cierra y vuelve a abrir PowerShell.
3. Descargar los paquetes de Flutter:
   ```powershell
   flutter pub get
   ```
4. Comprobar que todo está bien. Deben salir 0 problemas y 34 pruebas aprobadas:
   ```powershell
   flutter analyze
   flutter test
   ```
5. Abrir la app en Chrome:
   ```powershell
   flutter run -d chrome --web-port=5000
   ```
   Para probarla en el celular, en la misma red Wi-Fi:
   ```powershell
   flutter run -d web-server --web-hostname=0.0.0.0 --web-port=5050 --release
   ```
   Luego, en el celular, abre `http://IP-DEL-COMPUTADOR:5050`.

> Si al abrir la app no aparece algo nuevo, recarga la página. El navegador a veces guarda la versión anterior del catálogo.

---

## 2. Qué se hizo en esta sesión

### Acceso y Premium
- **Sin cuenta:** máximo 5 respuestas, contando las repeticiones. Después se pide crear la cuenta.
- **Cuenta gratis:** el nivel **Básico** es ilimitado en las secciones gratis:
  - Frecuencias (EQ, ruido rosa y tonos puros).
  - Intervalos.
  - Afinación.
  - Acordes mayores y menores (desde el 7 de diciembre).
- **Premium:**
  - Los niveles **Intermedio y Profesional**.
  - La mayor parte de **Diseño sonoro**.
  - Más adelante, **Dinámica**.
- Cuando alguien sin Premium gana el siguiente nivel, ve el mensaje "¡Lo lograste! El nivel X te espera en Premium".
- Las secciones Premium solo llevan un **candado discreto**, sin sombreado.
- Se agregó el texto **"la app se actualiza constantemente"** en la pantalla de planes y en el Home.
- **Escucha real** se retiró.

### Fluidez del audio
- **Precarga:** al abrir un ejercicio, el audio se empieza a descargar antes de dar Play, así suena casi al instante.
- **Compresión:** los audios de la app pasaron de WAV a AAC (`.m4a`). El peso bajó de cerca de **1 GB a unos 155 MB**.
  - Se revisaron los 1154 archivos: duran exactamente lo mismo que el original.
  - El tono de 16 kHz y la salsa conservan los agudos.
- **Los WAV originales no se borraron.** Están en la carpeta **`audio_masters/`**, con la misma organización que `assets/`.

### Nuevos ejercicios: EQ Avanzado → Filtros (60 ejercicios)
- Pasa altos y pasa bajos tipo Butterworth, con pendientes de 6, 12, 18 y 24 dB por octava.
- Usan **la salsa** (`music_instrumental_01`, primeros 10 s) y `music_attention_competing_01` (13 s).

| Nivel | Pregunta | Acceso |
|---|---|---|
| Básico | ¿Pasa altos o pasa bajos? | Gratis con cuenta |
| Intermedio | ¿Dónde está el corte? Por octavas | Premium |
| Profesional | ¿Qué pendiente tiene? Y el corte por tercios de octava | Premium |

- **Controles de calidad:**
  - Todo está a **-23 LUFS** para que nadie responda por volumen. A -20 LUFS algunos pasa altos superaban 0 dBFS.
  - El pico real máximo es -1,8 dBTP.
  - La respuesta de los filtros se midió y es exacta.
- **Revisar:** las explicaciones y consejos de estos ejercicios los escribió Claude. Conviene que el profesor los revise.

---

## 3. Regla nueva para los audios (importante)

1. Los WAV maestros viven en `audio_masters/`. La app solo usa `.m4a` en `assets/`.
2. Cada vez que se agregue un audio nuevo o se corra un generador de `tools/`, hay que ejecutar:
   ```powershell
   dart run tools/compress_audio.dart
   ```
   Este comando convierte solo lo nuevo y actualiza las rutas del catálogo.
3. Si se olvida ese paso, una prueba (`flutter test`) avisa qué audio falta.
4. Cada carpeta nueva de audio se declara en `pubspec.yaml`, como siempre.

---

## 4. Pendientes, en orden sugerido

1. **Probar los Filtros en el celular** y revisar las explicaciones.
2. **Más ejercicios de EQ por código:** hechos shelves, resonancias y problemas de voz y guitarra (25 de noviembre). Falta: **ancho de Q**.
3. **Diseño sonoro (Premium):** unos 150 ejercicios con los ambientes, la voz y los videos que ya existen:
   - Identificar el ambiente.
   - Ruido en la toma.
   - Voz clara o apagada.
   - Cerca o lejos.
   - Paneo.
   - Saturación.
4. **Nombre de la app.** Propuestas: Loudness Ear, Loudness EarLab, EarLab, Oído Pro, Escucha Activa, Sonic Mentor, TrueEar. Falta revisar qué dominios están libres.
5. **Precios** (decididos el 4 de diciembre y ya visibles en la pantalla de planes):
   - Mensual: 15.000 COP. Estudiante: 8.000 COP al mes. Anual: 99.000 COP (equivale a 8.250 al mes).
   - Falta: cobrar de verdad (pasarela de pago), precio internacional en USD y cómo se verifica el correo de estudiante.
6. **Carpeta `eq_band`** (168 MB en `audio_masters/`, ningún ejercicio la usa). Decidir si se borra.

### Material para traer del estudio
- Proyecto de salsa: piano y base melódica, en WAV.
- Voz cantada, para EQ de voz y afinación.
- Grabaciones originales de guitarra (con sus CSV), para auditar nota por nota la afinación en contexto. Hoy la guitarra está excluida.
- Grabaciones para Dinámica (ver `docs/Ear_Trainer_guia_de_grabacion_afinacion.docx`).

---

## 5. Archivos clave

| Archivo | Qué es |
|---|---|
| `CLAUDE.md` | Decisiones de producto y reglas de trabajo. Claude lo lee al empezar. |
| `docs/ESTADO_DEL_PROYECTO.md` | Este informe |
| `docs/Ear_Trainer_plan_de_ejercicios_y_acceso.docx` | Plan de ejercicios y niveles de acceso |
| `tools/compress_audio.dart` | Convierte los masters WAV a `.m4a` |
| `tools/generate_filters.dart` | Genera los ejercicios de Filtros |
| `lib/features/modules/models/practice_levels.dart` | Niveles y qué es Premium |
| `lib/features/subscription/.../plans_screen.dart` | Pantalla de planes (los precios se ponen aquí) |

**Para retomar con Claude en el estudio:** abre el proyecto y dile "Lee `docs/ESTADO_DEL_PROYECTO.md` y continuemos con el pendiente 1".
