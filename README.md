# Lectura bíblica para Omarchy

Widget para la barra de Omarchy que ayuda a llevar el hábito de lectura diaria de la Biblia con [wol.jw.org](https://wol.jw.org/es/wol/b/r4/lp-s/nwtsty/1/1).

## Funciones

- **Hoy:** Muestra libro, capítulo y versículo guardado, meta diaria configurable (`1`–`5` cap./día o plan de **1 año**), cálculo de adelanto/atraso y progreso total sobre los **1,189 capítulos**.
- **Lector integrado:** Descarga el capítulo actual desde `wol.jw.org` para leerlo dentro del popup; al tocar un versículo queda guardado como marcador.
- **Omawrite / JW.ORG:** Permite abrir el capítulo actual en `omawrite` (como Markdown) o directo en la webapp de `wol.jw.org`.
- **Calendario:** Cuadrícula de actividad de las últimas 12 semanas, racha actual y fecha estimada de finalización.
- **Datos locales:** Todo se guarda en `~/.local/state/omarchy/plugins/jhair.lectura-biblica/state.json`.

## Instalación local

```bash
omarchy plugin add /home/jhair/Projects/Personales/lectura-biblica --enable
```

Si los cambios no aparecen: `omarchy restart shell`
