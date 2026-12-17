.pragma library

var BOOKS = [
  ["Génesis", "Gén", 50],
  ["Éxodo", "Éx", 40],
  ["Levítico", "Lv", 27],
  ["Números", "Núm", 36],
  ["Deuteronomio", "Dt", 34],
  ["Josué", "Jos", 24],
  ["Jueces", "Jue", 21],
  ["Rut", "Rut", 4],
  ["1 Samuel", "1Sa", 31],
  ["2 Samuel", "2Sa", 24],
  ["1 Reyes", "1Re", 22],
  ["2 Reyes", "2Re", 25],
  ["1 Crónicas", "1Cr", 29],
  ["2 Crónicas", "2Cr", 36],
  ["Esdras", "Esd", 10],
  ["Nehemías", "Neh", 13],
  ["Ester", "Est", 10],
  ["Job", "Job", 42],
  ["Salmos", "Sal", 150],
  ["Proverbios", "Pr", 31],
  ["Eclesiastés", "Ec", 12],
  ["Cantar de los Cantares", "Cnt", 8],
  ["Isaías", "Is", 66],
  ["Jeremías", "Jer", 52],
  ["Lamentaciones", "Lm", 5],
  ["Ezequiel", "Ez", 48],
  ["Daniel", "Dn", 12],
  ["Oseas", "Os", 14],
  ["Joel", "Jl", 3],
  ["Amós", "Am", 9],
  ["Abdías", "Abd", 1],
  ["Jonás", "Jon", 4],
  ["Miqueas", "Miq", 7],
  ["Nahúm", "Nah", 3],
  ["Habacuc", "Hab", 3],
  ["Sofonías", "Sof", 3],
  ["Ageo", "Ag", 2],
  ["Zacarías", "Zac", 14],
  ["Malaquías", "Mal", 4],
  ["Mateo", "Mt", 28],
  ["Marcos", "Mr", 16],
  ["Lucas", "Lc", 24],
  ["Juan", "Jn", 21],
  ["Hechos", "Hch", 28],
  ["Romanos", "Ro", 16],
  ["1 Corintios", "1Co", 16],
  ["2 Corintios", "2Co", 13],
  ["Gálatas", "Gál", 6],
  ["Efesios", "Ef", 6],
  ["Filipenses", "Flp", 4],
  ["Colosenses", "Col", 4],
  ["1 Tesalonicenses", "1Ts", 5],
  ["2 Tesalonicenses", "2Ts", 3],
  ["1 Timoteo", "1Ti", 6],
  ["2 Timoteo", "2Ti", 4],
  ["Tito", "Tit", 3],
  ["Filemón", "Flm", 1],
  ["Hebreos", "Heb", 13],
  ["Santiago", "Snt", 5],
  ["1 Pedro", "1Pe", 5],
  ["2 Pedro", "2Pe", 3],
  ["1 Juan", "1Jn", 5],
  ["2 Juan", "2Jn", 1],
  ["3 Juan", "3Jn", 1],
  ["Judas", "Jud", 1],
  ["Apocalipsis", "Ap", 22]
]

var TOTAL_CHAPTERS = (function () {
  var sum = 0
  for (var i = 0; i < BOOKS.length; i++) sum += BOOKS[i][2]
  return sum
})()

function pad2(n) {
  return n < 10 ? "0" + n : String(n)
}

function dateKey(d) {
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

function todayKey() {
  return dateKey(new Date())
}

function parseLocalDate(key) {
  var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(key || ""))
  if (!m) return new Date()
  return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12, 0, 0)
}

function addDays(key, days) {
  var d = parseLocalDate(key)
  d.setDate(d.getDate() + days)
  return dateKey(d)
}

function daysBetween(startKey, endKey) {
  var a = parseLocalDate(startKey)
  var b = parseLocalDate(endKey)
  return Math.round((b.getTime() - a.getTime()) / 86400000)
}

function bookInfo(bookNum) {
  var idx = Math.max(1, Math.min(BOOKS.length, Number(bookNum) || 1)) - 1
  var b = BOOKS[idx]
  return { id: idx + 1, name: b[0], abbr: b[1], chapters: b[2] }
}

function clampPosition(book, chapter, verse) {
  var b = bookInfo(book)
  var ch = Math.max(1, Math.min(b.chapters, Number(chapter) || 1))
  var v = Math.max(0, Number(verse) || 0)
  return { book: b.id, chapter: ch, verse: v }
}

function chapterIndex(book, chapter) {
  var pos = clampPosition(book, chapter, 0)
  var idx = 0
  for (var i = 0; i < pos.book - 1; i++) idx += BOOKS[i][2]
  return idx + (pos.chapter - 1)
}

function nextPosition(book, chapter) {
  var b = bookInfo(book)
  if (chapter < b.chapters) return { book: b.id, chapter: chapter + 1, completed: false }
  if (b.id < BOOKS.length) return { book: b.id + 1, chapter: 1, completed: false }
  return { book: b.id, chapter: b.chapters, completed: true }
}

function prevPosition(book, chapter) {
  var b = bookInfo(book)
  if (chapter > 1) return { book: b.id, chapter: chapter - 1 }
  if (b.id > 1) {
    var prevBook = bookInfo(b.id - 1)
    return { book: prevBook.id, chapter: prevBook.chapters }
  }
  return { book: 1, chapter: 1 }
}

function defaultState() {
  return {
    book: 1,
    chapter: 1,
    verse: 0,
    completed: false,
    goalMode: "fixed",
    chaptersPerDay: 2,
    startDate: todayKey(),
    history: {}
  }
}

function normalizeState(raw) {
  var def = defaultState()
  if (!raw || typeof raw !== "object") return def
  var pos = clampPosition(raw.book, raw.chapter, raw.verse)
  var mode = raw.goalMode === "year" ? "year" : "fixed"
  var cpd = Math.max(1, Math.min(20, Number(raw.chaptersPerDay) || 2))
  var start = /^\d{4}-\d{2}-\d{2}$/.test(String(raw.startDate || "")) ? raw.startDate : def.startDate
  var hist = {}
  if (raw.history && typeof raw.history === "object") {
    for (var k in raw.history) {
      if (/^\d{4}-\d{2}-\d{2}$/.test(k)) {
        var val = Math.max(0, Number(raw.history[k]) || 0)
        if (val > 0) hist[k] = val
      }
    }
  }
  return {
    book: pos.book,
    chapter: pos.chapter,
    verse: pos.verse,
    completed: !!raw.completed,
    goalMode: mode,
    chaptersPerDay: cpd,
    startDate: start,
    history: hist
  }
}

function dailyRate(state) {
  return state.goalMode === "year" ? (TOTAL_CHAPTERS / 365) : Math.max(1, state.chaptersPerDay)
}

function computeStats(state) {
  var today = todayKey()
  var elapsed = Math.max(1, daysBetween(state.startDate, today) + 1)
  var completedCount = state.completed ? TOTAL_CHAPTERS : chapterIndex(state.book, state.chapter)
  var remaining = Math.max(0, TOTAL_CHAPTERS - completedCount)
  var rate = dailyRate(state)
  var expected = state.goalMode === "year"
    ? Math.min(TOTAL_CHAPTERS, Math.ceil(elapsed * TOTAL_CHAPTERS / 365))
    : Math.min(TOTAL_CHAPTERS, elapsed * state.chaptersPerDay)
  var delta = completedCount - expected
  var daysDelta = Math.round(Math.abs(delta) / rate)
  var todayCount = (state.history && state.history[today]) ? state.history[today] : 0
  var todayGoal = state.goalMode === "year" ? Math.ceil(TOTAL_CHAPTERS / 365) : state.chaptersPerDay
  var pct = Math.round((completedCount / TOTAL_CHAPTERS) * 1000) / 10
  var estFinish = remaining === 0 ? today : addDays(today, Math.ceil(remaining / rate))

  return {
    completedCount: completedCount,
    totalChapters: TOTAL_CHAPTERS,
    remaining: remaining,
    percent: pct,
    daysElapsed: elapsed,
    expected: expected,
    delta: delta,
    daysDelta: daysDelta,
    todayCount: todayCount,
    todayGoal: todayGoal,
    estFinish: estFinish,
    streak: computeStreak(state.history, today)
  }
}

function computeStreak(history, today) {
  if (!history) return 0
  var cursor = (history[today] || 0) > 0 ? today : addDays(today, -1)
  var count = 0
  while ((history[cursor] || 0) > 0 && count < 3650) {
    count++
    cursor = addDays(cursor, -1)
  }
  return count
}

function calendarGrid(history, weeks) {
  var numWeeks = weeks || 12
  var today = todayKey()
  var todayDate = parseLocalDate(today)
  // Lunes = 0 .. Domingo = 6
  var weekday = (todayDate.getDay() + 6) % 7
  var weekStart = addDays(today, -weekday)
  var gridStart = addDays(weekStart, -(numWeeks - 1) * 7)
  var columns = []
  for (var w = 0; w < numWeeks; w++) {
    var col = []
    for (var r = 0; r < 7; r++) {
      var k = addDays(gridStart, w * 7 + r)
      col.push({
        date: k,
        count: (history && history[k]) ? history[k] : 0,
        isToday: k === today,
        future: k > today
      })
    }
    columns.push(col)
  }
  return columns
}

function decodeHtml(html) {
  return String(html || "")
    .replace(/<[^>]*>/g, "")
    .replace(/&nbsp;|\u00a0|\u202f/g, " ")
    .replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&")
    .replace(/\s+/g, " ").trim()
}

function cleanVerseHtml(fragment) {
  return decodeHtml(
    String(fragment || "")
      .replace(/<a[^>]*class="[^"]*\b(?:fn|b|cl|vl)\b[^"]*"[^>]*>[\s\S]*?<\/a>/g, "")
  )
}

function parseChapter(raw) {
  try {
    var data = JSON.parse(raw)
    var html = String(data.content || "")
    var title = decodeHtml(data.title || "")
    if (!html) return null

    // Eliminar encabezado del libro (<header>...</header>) para no duplicar título.
    html = html.replace(/<header>[\s\S]*?<\/header>/gi, "")

    var spanRe = /<span[^>]*\bid="v\d+-\d+-(\d+)-(\d+)"[^>]*class="[^"]*\bv\b[^"]*"[^>]*>([\s\S]*?)<\/span>/g
    var versesMap = {}
    var verseOrder = []
    var match
    while ((match = spanRe.exec(html)) !== null) {
      var vNum = Number(match[1])
      var text = cleanVerseHtml(match[3])
      if (!text) continue
      if (versesMap[vNum] === undefined) {
        versesMap[vNum] = text
        verseOrder.push(vNum)
      } else {
        versesMap[vNum] += "\n" + text
      }
    }

    if (verseOrder.length === 0) return null
    var verses = []
    for (var i = 0; i < verseOrder.length; i++) {
      var n = verseOrder[i]
      verses.push({ num: n, text: versesMap[n] })
    }
    return { title: title, verses: verses }
  } catch (e) {
    return null
  }
}

function toMarkdown(parsed, bookName, chapter) {
  if (!parsed || !parsed.verses) return ""
  var lines = ["# " + (parsed.title || (bookName + " " + chapter)), ""]
  for (var i = 0; i < parsed.verses.length; i++) {
    var v = parsed.verses[i]
    if (v.num === 0) lines.push("*" + v.text + "*")
    else lines.push("**" + v.num + ".** " + v.text)
    lines.push("")
  }
  return lines.join("\n")
}

function chapterWebUrl(book, chapter) {
  var pos = clampPosition(book, chapter, 0)
  return "https://wol.jw.org/es/wol/b/r4/lp-s/nwtsty/" + pos.book + "/" + pos.chapter
}

function chapterApiUrl(book, chapter) {
  var pos = clampPosition(book, chapter, 0)
  return "https://wol.jw.org/wol/b/r4/lp-s/nwtsty/" + pos.book + "/" + pos.chapter
}
