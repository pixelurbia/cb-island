.pragma library

/**
 * Parse LRC text into [{tMs, text}] sorted by tMs.
 * Handles [mm:ss], [mm:ss.x], [mm:ss.xx], [mm:ss.xxx].
 * Multiple timestamps per line each produce an entry with the same text.
 * Metadata tags like [ar:...] are skipped.
 * Lines with timestamps but no text produce empty-string entries.
 */
function parseLRC(lrcText) {
    var rawLines = lrcText.split("\n")
    var results = []
    var tsPattern = /\[(\d+):(\d+)(?:\.(\d+))?\]/g

    for (var i = 0; i < rawLines.length; i++) {
        var line = rawLines[i]
        var matches = []
        var m
        tsPattern.lastIndex = 0

        while ((m = tsPattern.exec(line)) !== null) {
            var minutes = parseInt(m[1])
            var seconds = parseInt(m[2])
            var fracStr = m[3]
            var fracMs = 0
            if (fracStr !== undefined && fracStr.length > 0) {
                var fracLen = fracStr.length
                var fracVal = parseInt(fracStr)
                if (fracLen === 1) {
                    fracMs = fracVal * 100
                } else if (fracLen === 2) {
                    fracMs = fracVal * 10
                } else if (fracLen === 3) {
                    fracMs = fracVal
                }
            }
            var tMs = (minutes * 60 + seconds) * 1000 + fracMs
            matches.push({ tMs: tMs, endPos: m.index + m[0].length })
        }

        if (matches.length === 0) {
            continue
        }

        var lastEnd = matches[matches.length - 1].endPos
        var text = line.substring(lastEnd).trim()

        for (var j = 0; j < matches.length; j++) {
            results.push({ tMs: matches[j].tMs, text: text })
        }
    }

    results.sort(function(a, b) { return a.tMs - b.tMs })
    return results
}

/**
 * Find index of the last line with tMs <= positionMs + offsetMs.
 * Returns -1 when lines is empty or before first line.
 * Binary search.
 */
function findCurrentLine(lines, positionMs, offsetMs) {
    if (!lines || lines.length === 0) return -1
    var adjustedPos = positionMs + (offsetMs || 0)
    var lo = 0
    var hi = lines.length - 1
    var result = -1

    while (lo <= hi) {
        var mid = (lo + hi) >> 1
        if (lines[mid].tMs <= adjustedPos) {
            result = mid
            lo = mid + 1
        } else {
            hi = mid - 1
        }
    }

    return result
}
