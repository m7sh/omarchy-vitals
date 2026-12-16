const test = require("node:test")
const assert = require("node:assert/strict")
const Model = require("../Model.js")

const sampleText = [
  "cpu  1000 50 300 8000 100 20 10 0 0 0",
  "cpu0 500 25 150 4000 50 10 5 0 0 0",
  "cpu1 500 25 150 4000 50 10 5 0 0 0",
  "intr 12345 0 0",
  "MemTotal:        7983012 kB",
  "MemFree:          627260 kB",
  "MemAvailable:    4968760 kB",
  "Buffers:            5868 kB",
  "Cached:          5195252 kB",
  "SwapTotal:       2097148 kB",
  "SwapFree:        2097148 kB",
  "0.42 0.31 0.25 2/980 12345",
  "12345.67 99999.00"
].join("\n")

test("parses one combined sample from proc files", () => {
  const s = Model.parseSample(sampleText)
  assert.equal(s.cpuTotal, 1000 + 50 + 300 + 8000 + 100 + 20 + 10)
  assert.equal(s.cpuIdle, 8100)
  assert.equal(s.cores, 2)
  assert.equal(s.memTotalKb, 7983012)
  assert.equal(s.memAvailableKb, 4968760)
  assert.equal(s.memUsedKb, 7983012 - 4968760)
  assert.equal(s.memPercent, 38)
  assert.equal(s.swapTotalKb, 2097148)
  assert.equal(s.swapUsedKb, 0)
  assert.deepEqual(s.loadAvg, [0.42, 0.31, 0.25])
  assert.equal(s.uptimeSeconds, 12345.67)
})

test("falls back to free + buffers + cached without MemAvailable", () => {
  const s = Model.parseSample(
    "cpu  10 0 10 80 0 0 0 0\n" +
    "MemTotal: 1000 kB\nMemFree: 100 kB\nBuffers: 100 kB\nCached: 300 kB\nSwapTotal: 0 kB\nSwapFree: 0 kB\n"
  )
  assert.equal(s.memAvailableKb, 500)
  assert.equal(s.memUsedKb, 500)
  assert.equal(s.memPercent, 50)
  assert.equal(s.loadAvg.length, 0)
})

test("an empty read is not a valid reading", () => {
  const s = Model.parseSample("")
  assert.equal(s.cpuTotal, 0)
  assert.equal(s.cores, 0)
  assert.equal(s.memTotalKb, 0)
  assert.equal(s.memPercent, -1)
  assert.equal(s.uptimeSeconds, 0)
})

test("cpuPercent uses the delta between snapshots", () => {
  const first = { total: 1000, idle: 800 }
  const second = { total: 1200, idle: 950 }
  // 200 ticks passed, 50 busy -> 25%.
  assert.equal(Model.cpuPercent({ total: first.total, idle: first.idle }, second), 25)
  assert.equal(Model.cpuPercent(null, second), -1)
  assert.equal(Model.cpuPercent({ total: 1200, idle: 950 }, { total: 1200, idle: 950 }), -1)
  assert.equal(Model.cpuPercent({ total: 100, idle: 100 }, { total: 200, idle: 200 }), 0)
  assert.equal(Model.cpuPercent({ total: 100, idle: 0 }, { total: 200, idle: 0 }), 100)
})

test("cpuPercent clamps odd counter results", () => {
  assert.equal(Model.cpuPercent({ total: 100, idle: 90 }, { total: 200, idle: 10 }), 100)
  assert.equal(Model.cpuPercent({ total: 900, idle: 100 }, { total: 100, idle: 200 }), -1)
})

test("appendHistory keeps a bounded tail and ignores invalid values", () => {
  assert.deepEqual(Model.appendHistory([], 12.4, 3), [12])
  assert.deepEqual(Model.appendHistory([1, 2, 3], 4, 3), [2, 3, 4])
  assert.deepEqual(Model.appendHistory([5], NaN, 3), [5])
  assert.deepEqual(Model.appendHistory([], 150, 3), [100])
  assert.deepEqual(Model.appendHistory([], -5, 3), [0])
})

test("percentLabel shows a percentage or a dash", () => {
  assert.equal(Model.percentLabel(38), "38%")
  assert.equal(Model.percentLabel(-1), "--")
  assert.equal(Model.percentLabel(120), "100%")
})

test("percentValue shows the bare number or a dash", () => {
  assert.equal(Model.percentValue(38), "38")
  assert.equal(Model.percentValue(-1), "--")
  assert.equal(Model.percentValue(120), "100")
})

test("formats single and paired memory sizes", () => {
  assert.equal(Model.formatKib(512), "512 KiB")
  assert.equal(Model.formatKib(1536), "1.5 MiB")
  assert.equal(Model.formatKib(20 * 1024), "20 MiB")
  assert.equal(Model.formatKib(7983012), "7.6 GiB")
  assert.equal(Model.formatPairKib(3014252, 7983012), "2.9 / 7.6 GiB")
  assert.equal(Model.formatPairKib(0, 2097148), "0 / 2.0 GiB")
  assert.equal(Model.formatPairKib(512, 512 * 1024), "0.50 / 512 MiB")
  assert.equal(Model.formatPairKib(10, 0), "--")
})

test("formats uptime and history spans", () => {
  assert.equal(Model.formatUptime(42), "42s")
  assert.equal(Model.formatUptime(120), "2m")
  assert.equal(Model.formatUptime(135), "2m")
  assert.equal(Model.formatUptime(3600), "1h")
  assert.equal(Model.formatUptime(7200 + 60 * 14), "2h 14m")
  assert.equal(Model.formatUptime(3 * 86400 + 4 * 3600), "3d 4h")
  assert.equal(Model.formatSpan(45), "45s")
  assert.equal(Model.formatSpan(120), "2m")
  assert.equal(Model.formatSpan(3600), "1h")
})

test("formatters go through a supplied localizer", () => {
  const comma = (v, d) => d === undefined ? String(v).replace(".", ",") : Number(v).toFixed(d).replace(".", ",")
  assert.equal(Model.percentLabel(38, comma), "38%")
  assert.equal(Model.formatKib(7983012, comma), "7,6 GiB")
  assert.equal(Model.formatUptime(7200 + 60 * 14, comma), "2h 14m")
})
