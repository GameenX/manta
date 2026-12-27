# Manta

Registra tu tiempo en cama con el iPhone y lo guarda en la app Salud. Sin Apple Watch y **sin tocar nada**: empieza cuando se activa el Enfoque Sueño y termina cuando se desactiva.

**Estado:** primera versión. Compila y pasa las pruebas en el simulador, pero falta probarla en un iPhone real.

## Cómo funciona

1. iOS activa Sueño a tu hora. Una automatización de Atajos avisa a Manta y empieza el registro.
2. Durante la noche hay una Live Activity con **Pausar** y **Parar**. No hace falta tocarla.
3. iOS desactiva Sueño por la mañana. Manta cierra la noche y el atajo la guarda en Salud como «En cama».

Los únicos botones de una noche normal son los de pausar, reanudar y parar, y solo si quieres usarlos.

### Si algo falla

| Qué pasa | Qué hace Manta sola |
| --- | --- |
| No llega el inicio | Lo estima por la mañana: cuándo quedó quieto el iPhone |
| No llega el final | Lo estima cuando llega la siguiente señal de inicio |
| Salud no acepta la muestra | La deja pendiente y la reintenta con la próxima señal |
| Desactivas y vuelves a activar Sueño de madrugada | Guarda dos tramos |

Estimar necesita el permiso de Movimiento y al menos tres horas seguidas con el iPhone quieto. Sin esos datos no se inventa ninguna hora: la noche queda «Sin registro» y se puede añadir a mano.

## Instalar

La compilación de **Releases** no está firmada. Se firma con tu Apple ID al instalarla desde una PC:

1. Descarga `manta.ipa` desde Releases.
2. Instálala con [Sideloadly](https://sideloadly.io) en Windows. **No actives la opción de quitar extensiones**: la Live Activity es una.
3. En el iPhone, activa **Ajustes > Privacidad y seguridad > Modo de desarrollador** y reinicia.
4. En **Ajustes > General > VPN y gestión de dispositivos**, confía en tu Apple ID.

Con un Apple ID gratuito la firma vence a los 7 días. Manta avisa el día antes. Vuelve a instalarla encima, sin borrarla, para conservar las noches.

## Configurar (una sola vez)

Abre Manta, toca **Configurar los atajos** y permite movimiento y avisos. Después, en la app **Atajos**:

### 1. El atajo «Manta Salud»

Crea un atajo con ese nombre exacto y estas acciones:

1. **Tramos para Salud** (Manta)
2. **Repetir con todos los elementos**, sobre el resultado anterior. Dentro:
   - **Registrar muestra de salud**: tipo *Sueño*, valor *En cama*, inicio = *Repetir elemento › Inicio*, fin = *Repetir elemento › Fin*
   - **Confirmar guardado en Salud** (Manta), con *Repetir elemento*

Para guardar también los ratos despierto, añade debajo de *Terminar repetición* una segunda parte igual:

3. **Despertares para Salud** (Manta)
4. **Repetir con todos los elementos**, sobre *Despertares para Salud*. Dentro:
   - **Registrar muestra de salud**: tipo *Sueño*, valor *Despierto*, inicio y fin = los de este *Repetir elemento*
   - **Confirmar guardado en Salud** (Manta), con este *Repetir elemento*

El orden importa: si Salud falla, la confirmación no se ejecuta y Manta sabe que tiene que reintentarlo.

### 2. Automatización al acostarte

**Automatización › Enfoque › Sueño › Al activar › Ejecutar inmediatamente**

1. **Empezar registro** (Manta)
2. **Ejecutar atajo**: *Manta Salud*

### 3. Automatización al levantarte

**Automatización › Enfoque › Sueño › Al desactivar › Ejecutar inmediatamente**

1. **Terminar registro** (Manta)
2. **Ejecutar atajo**: *Manta Salud*

Si Sueño no aparece dentro de Enfoque, usa la automatización **Sueño** con *Comienza la hora de dormir* y *Al despertar*.

### Probarlo

Activa Sueño a mano, espera más de diez minutos y desactívalo. La primera vez iOS pedirá permisos para Salud y para la Live Activity; acéptalos para que no vuelva a preguntar.

## Límites

- Mide el tiempo **en cama**, no el sueño: el iPhone solo no puede saber cuándo te duermes.
- Los ratos **despierto** son una estimación: caminar al menos 30 segundos con el iPhone o usarlo cinco minutos. Un golpe o mirar la hora no cuentan, y si te despiertas sin tocarlo no se entera. No restan tiempo en cama.
- Si usas *Relajación*, iOS activa Sueño antes de la hora de dormir y ese rato también cuenta.
- La Live Activity dura 8 horas como máximo. El registro sigue aunque la tarjeta deje de actualizarse.
- Las noches de menos de 10 minutos se ignoran.
- Al corregir una noche ya guardada, la muestra antigua se borra desde la app Salud. Manta no puede hacerlo.
- Manta no usa HealthKit directamente: por eso escribe en Salud a través de Atajos.

Los datos se quedan en el iPhone. La app no se conecta a internet.

## Desarrollo

`project.yml` genera el proyecto de Xcode con [XcodeGen](https://github.com/yonaskolb/XcodeGen).

| Carpeta | Contenido |
| --- | --- |
| `Core` | Reglas de la noche, estimación y avisos, sin dependencias de iOS |
| `App` | Estado, acciones de Atajos y pantallas |
| `Shared` | Lo común a la app y la Live Activity |
| `Widget` | Live Activity e Isla Dinámica |

Cada cambio en `main` pasa las pruebas, compila y publica un Release.

La tipografía es [Wix Madefor](https://github.com/wix/wixmadefor), con licencia OFL (`Recursos/Fuentes/OFL.txt`).
