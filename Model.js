// Pure helpers for the Vitals bar widget. No QML imports here so the same
// functions can run under Node in tests.

// Display numbers go through the shell's I18n.formatNumber when QML passes
// it; tests leave it out and get plain English digits.
function formatter(fmt) {
  return typeof fmt === "function"
    ? fmt
    : function(v, d) { return d === undefined ? String(v) : Number(v).toFixed(d) }
}

function clamp(value, lo, hi) {
  return Math.max(lo, Math.min(hi, value))
}

function numberField(fields, key) {
  var value = fields[key]
  return value === undefined ? 0 : value
}

// Reads the concatenated output of /proc/stat, /proc/meminfo, /proc/loadavg
// and /proc/uptime in one pass.
function parseSample(raw) {
  var lines = String(raw || "").split(/\r?\n/)
  var fields = {}
  var result = {
    cpuTotal: 0,
    cpuIdle: 0,
    cores: 0,
    memTotalKb: 0,
    memAvailableKb: 0,
    memUsedKb: 0,
    memPercent: -1,
    swapTotalKb: 0,
    swapUsedKb: 0,
    loadAvg: [],
    uptimeSeconds: 0
  }
  var seenCpu = false

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    if (!line) continue

    if (!seenCpu) {
      var cpu = /^cpu\s+(.+)$/.exec(line)
      if (cpu) {
        var parts = cpu[1].trim().split(/\s+/)
        var nums = []
        for (var p = 0; p < parts.length && p < 8; p++) {
          var n = Number(parts[p])
          if (isFinite(n)) nums.push(n)
        }
        if (nums.length >= 4) {
          var total = 0
          for (var t = 0; t < nums.length; t++) total += nums[t]
          result.cpuTotal = total
          result.cpuIdle = nums[3] + (nums[4] || 0)
        }
        seenCpu = true
        continue
      }
    }

    if (/^cpu\d+\s/.test(line)) {
      result.cores++
      continue
    }

    var kv = /^([A-Za-z_()0-9]+):\s+(\d+)\s*kB/.exec(line)
    if (kv) {
      fields[kv[1]] = parseInt(kv[2], 10)
      continue
    }

    // /proc/loadavg: three load averages, then running/total and last pid.
    if (result.loadAvg.length === 0 &&
        /^\d+(?:\.\d+)?\s+\d+(?:\.\d+)?\s+\d+(?:\.\d+)?\s+\d+\/\d+\s+\d+\s*$/.test(line)) {
      var loads = line.trim().split(/\s+/)
      result.loadAvg = [Number(loads[0]), Number(loads[1]), Number(loads[2])]
      continue
    }

    // /proc/uptime: uptime and idle seconds.
    if (result.uptimeSeconds === 0 &&
        /^\d+(?:\.\d+)?\s+\d+(?:\.\d+)?\s*$/.test(line)) {
      result.uptimeSeconds = Number(line.trim().split(/\s+/)[0])
    }
  }

  result.memTotalKb = numberField(fields, "MemTotal")
  var available = fields.MemAvailable !== undefined
    ? fields.MemAvailable
    : numberField(fields, "MemFree") + numberField(fields, "Buffers") + numberField(fields, "Cached")
  result.memAvailableKb = available
  result.memUsedKb = Math.max(0, result.memTotalKb - available)
  result.memPercent = memoryPercent(result.memUsedKb, result.memTotalKb)

  result.swapTotalKb = numberField(fields, "SwapTotal")
  var swapFree = numberField(fields, "SwapFree")
  result.swapUsedKb = Math.max(0, result.swapTotalKb - swapFree)

  return result
}

function memoryPercent(usedKb, totalKb) {
  var used = Number(usedKb)
  var total = Number(totalKb)
  if (!isFinite(used) || !isFinite(total) || total <= 0) return -1
  return clamp(Math.round((used / total) * 100), 0, 100)
}

// Busy share of the CPU between two /proc/stat snapshots ({ total, idle }).
function cpuPercent(previous, current) {
  if (!previous || !current) return -1
  var deltaTotal = Number(current.total) - Number(previous.total)
  var deltaIdle = Number(current.idle) - Number(previous.idle)
  if (!isFinite(deltaTotal) || !isFinite(deltaIdle) || deltaTotal <= 0) return -1
  var busy = clamp(deltaTotal - deltaIdle, 0, deltaTotal)
  return clamp(Math.round((busy / deltaTotal) * 100), 0, 100)
}

function appendHistory(history, value, limit) {
  var max = Math.max(1, Math.floor(Number(limit) || 1))
  var next = Array.isArray(history) ? history.slice() : []
  var n = Number(value)
  if (isFinite(n)) {
    next.push(clamp(Math.round(n), 0, 100))
  }
  if (next.length > max) next = next.slice(next.length - max)
  return next
}

function percentValue(percent, fmt) {
  var f = formatter(fmt)
  var n = Number(percent)
  if (!isFinite(n) || n < 0) return "--"
  return f(clamp(Math.round(n), 0, 100))
}

function percentLabel(percent, fmt) {
  var value = percentValue(percent, fmt)
  return value === "--" ? value : value + "%"
}

function formatKib(kb, fmt) {
  var f = formatter(fmt)
  var n = Number(kb)
  if (!isFinite(n) || n < 0) n = 0

  if (n < 1024) return f(Math.round(n)) + " KiB"
  if (n < 1024 * 1024) {
    var mib = n / 1024
    return f(mib, mib >= 10 ? 0 : 1) + " MiB"
  }
  var gib = n / (1024 * 1024)
  return f(gib, gib >= 10 ? 0 : 1) + " GiB"
}

function decimalsFor(value) {
  if (value === 0) return 0
  if (value >= 10) return 0
  if (value >= 1) return 1
  return 2
}

// Two sizes in one shared unit, e.g. "2.9 / 7.6 GiB".
function formatPairKib(usedKb, totalKb, fmt) {
  var f = formatter(fmt)
  var total = Number(totalKb)
  if (!isFinite(total) || total <= 0) return "--"
  var used = Math.max(0, Number(usedKb) || 0)

  var divisor = 1
  var unit = "KiB"
  if (total >= 1024 * 1024) {
    divisor = 1024 * 1024
    unit = "GiB"
  } else if (total >= 1024) {
    divisor = 1024
    unit = "MiB"
  }

  var usedValue = used / divisor
  var totalValue = total / divisor
  return f(usedValue, decimalsFor(usedValue)) + " / " +
    f(totalValue, decimalsFor(totalValue)) + " " + unit
}

function formatUptime(seconds, fmt) {
  var f = formatter(fmt)
  var s = Math.max(0, Math.floor(Number(seconds) || 0))
  if (s < 60) return f(s) + "s"
  var m = Math.floor(s / 60)
  if (m < 60) return f(m) + "m"
  var h = Math.floor(m / 60)
  var remM = m % 60
  if (h < 24) return remM > 0 ? f(h) + "h " + f(remM) + "m" : f(h) + "h"
  var d = Math.floor(h / 24)
  var remH = h % 24
  return remH > 0 ? f(d) + "d " + f(remH) + "h" : f(d) + "d"
}

function formatSpan(seconds, fmt) {
  var f = formatter(fmt)
  var s = Math.max(0, Math.round(Number(seconds) || 0))
  if (s < 60) return f(s) + "s"
  if (s < 3600) return f(Math.max(1, Math.round(s / 60))) + "m"
  return f(Math.max(1, Math.round(s / 3600))) + "h"
}

if (typeof module !== "undefined") {
  module.exports = {
    parseSample: parseSample,
    memoryPercent: memoryPercent,
    cpuPercent: cpuPercent,
    appendHistory: appendHistory,
    percentValue: percentValue,
    percentLabel: percentLabel,
    formatKib: formatKib,
    formatPairKib: formatPairKib,
    formatUptime: formatUptime,
    formatSpan: formatSpan
  }
}
