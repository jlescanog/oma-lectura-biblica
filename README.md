# Lectura bíblica para Omarchy

Widget para la barra de Omarchy que ayuda a llevar el hábito de lectura diaria de la Biblia con [wol.jw.org](https://wol.jw.org/es/wol/b/r4/lp-s/nwtsty/1/1).
Es un proyecto personal, no oficial.

- **Hoy:** Muestra tu libro, capítulo y versículo guardado, el progreso del día y total sobre los 1,189 capítulos, indicador de atraso/adelanto, meta configurable (`1`–`5` cap./día o plan de **1 año**) y botón `✓ Capítulo leído`.
- **Lector:** Descarga el capítulo actual para leerlo dentro del popup; al tocar cualquier versículo queda guardado como marcador.
- **Calendario:** Cuadrícula de las últimas 12 semanas, racha de días consecutivos y fecha estimada de finalización.
- **Botón `JW.ORG` / `Omawrite`:** Abre el capítulo exacto en la app web o en `omawrite`.

Todo el progreso se guarda localmente en `~/.local/state/omarchy/plugins/jhair.lectura-biblica/state.json`. Necesita `curl`, un navegador basado en Chromium (para `JW.ORG`) y `omawrite` (opcional, para el botón `Omawrite`).

## Instalación

```bash
omarchy plugin add <url-del-repositorio> --enable
omarchy bar put jhair.lectura-biblica --after jhair.texto-diario
```

*(Ejemplo si se sube como `omarchy-lectura-biblica`: `omarchy plugin add https://github.com/jlescanog/omarchy-lectura-biblica --enable`.)*

Para actualizarlo: `omarchy plugin update jhair.lectura-biblica`

Si los cambios no aparecen: `omarchy restart shell`
