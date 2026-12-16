# Vitals (`mush.vitals`)

A small, sleek CPU and memory monitor for the [Omarchy](https://omarchy.org/) bar.

![Vitals bar widget](preview.png)

Each reading has a slim meter underneath. Icons match the rest of the bar
through the shell's optical glyph renderer, and a reading turns the bar's
active color at `warnPercent` (90% by default).

## Features

- **CPU and memory at a glance**: speedometer and microchip icons with live
  percentages and thin accent meters.
- **Detail card** on left click: CPU and memory history sparklines, core
  count, used/total memory, load average, uptime and swap.
- **Tooltip** on hover with CPU, cores, load average, memory and swap.
- **Quick actions**: right click opens `btop`, middle click samples right away.
- **Vertical bar support**: icons with micro meters underneath.
- **Theme and locale aware**: uses the live Omarchy theme tokens, Nerd Font
  optical glyphs and locale-formatted numbers.
- **Lightweight**: one `cat` per sample reading `/proc/stat`,
  `/proc/meminfo`, `/proc/loadavg` and `/proc/uptime`.

## Installation

```bash
omarchy plugin add https://github.com/m7sh/omarchy-vitals --enable
```

Then place it on the bar if needed:

```bash
omarchy bar put mush.vitals --section right
```

## Removal

```bash
omarchy plugin remove mush.vitals --yes
```

## Settings

```bash
omarchy bar set mush.vitals interval 2
omarchy bar set mush.vitals warnPercent 90
```

| Key | Default | Meaning |
| --- | --- | --- |
| `interval` | `2` | Seconds between samples (1–60). |
| `warnPercent` | `90` | Turn a meter urgent at this usage. |

## How it reads

One `cat` per sample reads `/proc/stat`, `/proc/meminfo`, `/proc/loadavg`
and `/proc/uptime`. CPU usage is the busy share between two `/proc/stat`
snapshots. Memory follows `free`'s used figure: total minus `MemAvailable`,
so reclaimable cache does not make the bar look full. History charts keep
the last 60 samples.

## Dependencies

- Omarchy Shell (`omarchy-shell`) / Quickshell
- A Nerd Font as the configured monospace font
- `btop` for the right-click action (optional)

## Development

```bash
node --test tests/model.test.js
omarchy plugin validate .
omarchy agent look plugin .
```

## License

MIT
