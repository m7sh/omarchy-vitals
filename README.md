# Vitals

A small CPU and memory monitor for the Omarchy bar: two icons with bare
numbers and slim meters underneath. The figures turn the bar's active color
at `warnPercent` (90% by default).

- Left click: open the detail card with CPU/memory history, cores, load
  average, uptime and swap.
- Right click: open btop.
- Middle click: sample right away.
- Hover: tooltip with the same readings.

On a vertical bar the two chips stack side by side with their micro meters
underneath, and the tooltip carries the numbers.

## Install

```bash
omarchy plugin add https://github.com/m7sh/omarchy-vitals.git --enable
```

## How it reads

One `cat` per sample reads `/proc/stat`, `/proc/meminfo`, `/proc/loadavg`
and `/proc/uptime`. CPU usage is the busy share between two `/proc/stat`
snapshots. Memory follows `free`'s used figure: total minus `MemAvailable`,
so reclaimable cache does not make the bar look full. The history charts
keep the last 60 samples.

## Settings

```bash
omarchy bar set mush.vitals interval 2
omarchy bar set mush.vitals warnPercent 90
```

| Key | Default | Meaning |
| --- | --- | --- |
| `interval` | `2` | Seconds between samples (1–60). |
| `warnPercent` | `90` | Turn a meter urgent at this usage. |

## Development

```bash
node --test tests/model.test.js
omarchy plugin validate .
omarchy agent look plugin .
```
