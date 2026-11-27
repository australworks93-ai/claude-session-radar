# Radar de sesiones de Claude

**Cada chat de Claude Code es ciego a los otros. Esto los hace verse.**

Quien trabaja con cinco o seis sesiones de Claude Code en paralelo tiene cinco o
seis agentes que creen ser el único. Se pisan los archivos, y uno contradice una
decisión que tomaste en otra ventana hace diez minutos. Terminás de secretario,
repitiendo el mismo contexto en cada chat.

El radar lo resuelve **sin servidor, sin demonio, sin llamadas a ninguna API y
sin LLM**. Claude Code ya escribe todo en disco. Esto lo lee.

```
RADAR DE LAS OTRAS SESIONES (leído de sus transcripts en vivo, no de memoria)

▸ api-3f · ~/work/backend · recién
    dueño: "refactorizá el módulo de cobros y agregá tests"
    corrió: /code-review
    tocó: billing.py, test_billing.py

▸ web-9a · ~/work/frontend · hace 4 min
    dueño: "el botón de checkout tiene que pegarle al endpoint nuevo"
    tocó: Checkout.tsx, billing.py

⚠ MISMO ARCHIVO EN DOS SESIONES — releer antes de editar:
    /tmp/demo/billing.py ← api-3f, web-9a
```

## No avisa nada más: frena el pisotón

El bloque de arriba mantiene a cada sesión al tanto. Pero para cuando el agente
llega al `Edit`, ese aviso ya envejeció y nadie lo está frenando.

Por eso hay una segunda pieza: un hook `PreToolUse` que mira **el archivo
concreto que se está por escribir** y, si otra sesión viva lo tocó dentro de la
ventana, sale con `2`. Claude Code le muestra el motivo al agente y **la
escritura no ocurre**.

```
FRENO DEL RADAR · billing.py lo esta tocando OTRA sesion viva (api-3f)
y tu escritura la pisaria.

  1. Reelé /tmp/demo/billing.py AHORA (cambió desde que lo leíste).
  2. Rehacé tu edición sobre lo que hay, no sobre lo que recordabas.
  3. Commiteá por ruta explícita, jamás 'git add -A'.
```

Frena **una sola vez por archivo y por sesión**. Después de que el agente releyó,
volver a frenarlo sería fricción pura y terminaría esquivándolo.

## Instalación

```bash
git clone https://github.com/australworks93-ai/claude-session-radar.git
cd claude-session-radar
./install.sh
```

El instalador copia un script a `~/.claude/tools/`, fusiona tres hooks en
`~/.claude/settings.json` (**primero hace backup y después valida el JSON** — un
`settings.json` roto desactiva en silencio TODAS las settings de ese archivo) y
agrega el comando `/radar`. No toca nada más. `./install.sh --print` muestra el
JSON sin cambiar nada.

No hace falta reiniciar: Claude Code recarga `settings.json` en caliente. Los
chats ya abiertos lo toman en su próximo mensaje.

Para sacarlo: `./install.sh --uninstall`.

## Cómo funciona

| Archivo que Claude Code ya escribe | Qué le saca el radar |
|---|---|
| `~/.claude/sessions/<pid>.json` | `sessionId`, `cwd`, `pid` y el nombre con el que la sesión se deja mensajear (`api-3f`). Solo en Claude Code **2.1.224+**. |
| `~/.claude/projects/<slug>/<sessionId>.jsonl` | La conversación entera, un objeto JSON por línea. |
| `CLAUDE_CODE_SESSION_ID` | Quién soy *yo*, para no mostrarme a mí mismo. |

Una sesión está viva cuando **el proceso existe** (`kill -0` sobre el pid del
registro) **y** su transcript se tocó dentro de la ventana. Un registro huérfano
—Claude cerrado a lo bruto— no cuenta, porque su último prompt ya no es "lo que
está pasando".

Donde `~/.claude/sessions/` no existe (versión anterior), cae al plan B: deriva
las sesiones vivas de los transcripts tocados hace poco.

## Comandos

| | |
|---|---|
| `session_radar.py ver` | El parte de situación. (También `see`.) |
| `session_radar.py ver --hondo` | Más prompts por sesión y sin techo de sesiones. |
| `session_radar.py hook` | Para el harness. Se calla si nada cambió. |
| `session_radar.py guardian` | `PreToolUse`: corta la escritura que pisaría. |
| `session_radar.py anotar "..."` | Deja una decisión en la pizarra para los otros chats. |
| `session_radar.py pizarra` | Lee las notas recientes. |

La pizarra es el canal deliberado: `anotar "paso los cobros a Stripe, no toquen
billing.py"` y todas las otras sesiones lo ven en su próximo prompt.

## Configuración

| Variable | Default | |
|---|---|---|
| `RADAR_VENTANA_MIN` / `RADAR_WINDOW_MIN` | `45` | Minutos de silencio antes de que una sesión deje de contar como viva. |
| `RADAR_LANG` | según tu locale | `es` o `en`. El radar se imprime **dentro del contexto de Claude**, así que su idioma importa. |

## Decisiones de diseño que conviene no deshacer

No son gustos: cada una es un error ya cometido.

- **Nunca leer un transcript entero.** Pueden pesar cientos de MB. Hace `seek` a
  los últimos 350 KB: el relevamiento completo sobre 1 GB tarda ~35 ms.
- **Throttle por huella.** Sin él, el radar repite el mismo bloque en cada prompt
  y ensucia toda la conversación.
- **Techo de 6 sesiones** en el bloque automático. Entra en *cada* prompt: con
  doce chats abiertos comería el contexto en vez de ayudar. `/radar` no tiene
  techo, porque lo pedís a mano.
- **Solo los prompts del dueño**, nunca las respuestas del otro Claude: son diez
  veces más largas y aportan menos que la lista de archivos tocados.
- **Filtrar el ruido** que Claude Code mete en el turno del usuario: los
  `<system-reminder>`, la selección del editor, el cuerpo de las skills, el aviso
  de imagen pegada y la salida de los otros hooks. Sin ese filtro, el prompt real
  queda tapado.
- **Fallar en silencio.** Un hook que revienta no puede frenar a nadie: el script
  sale 0 siempre (salvo el `2` deliberado del guardián).

## Límites

- Solo ve las sesiones **de esa máquina**. Las de claude.ai en el navegador o en
  el celular no dejan transcript local.
- El nombre lindo (`api-3f`) requiere Claude Code 2.1.224+; sin eso, el id corto.
- Es **pasivo**: nadie se entera de que lo leyeron. Para interrumpir a otra sesión
  a propósito existe `SendMessage`, que es otra cosa y se usa para otra cosa.
- Probado en macOS y Linux. En Windows, usar `py -3` en los comandos de los hooks.

## Requisitos

Python 3.8+. Solo biblioteca estándar: nada que instalar, ninguna dependencia.

## Licencia

MIT. Ver [LICENSE](LICENSE).
