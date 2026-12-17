import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "jhair.lectura-biblica"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property string activeTab: "today" // "today" | "reader" | "calendar"
  property var stateData: Model.defaultState()
  property var stats: Model.computeStats(stateData)
  property var calendarCols: Model.calendarGrid(stateData.history, 12)
  property bool stateLoaded: false
  property string hoveredDayInfo: ""

  property var chapterData: null
  property string loadedChapterKey: ""
  property string requestedChapterKey: ""
  property bool chapterFailed: false
  property bool openInOmawriteAfterLoad: false

  readonly property var currentBook: Model.bookInfo(stateData.book)
  readonly property string barLabel: {
    if (stateData.completed) return "󰂺 ✓"
    var base = "󰂺 " + currentBook.abbr + " " + stateData.chapter
    return stateData.verse > 0 ? (base + ":" + stateData.verse) : base
  }

  function close() { popupOpen = false }

  function cloneState() {
    return JSON.parse(JSON.stringify(stateData))
  }

  function applyState(next, persist) {
    stateData = Model.normalizeState(next)
    stats = Model.computeStats(stateData)
    calendarCols = Model.calendarGrid(stateData.history, 12)
    if (persist !== false) saveState()
  }

  function saveState() {
    var payload = JSON.stringify(stateData)
    saver.command = [
      "sh", "-c",
      "mkdir -p \"$HOME/.local/state/omarchy/plugins/jhair.lectura-biblica\" && printf '%s\\n' \"$1\" > \"$HOME/.local/state/omarchy/plugins/jhair.lectura-biblica/state.json\"",
      "_", payload
    ]
    saver.running = true
  }

  function markChapterRead(openNextInReader) {
    if (stateData.completed) return
    var next = cloneState()
    var today = Model.todayKey()
    next.history[today] = (next.history[today] || 0) + 1
    next.verse = 0
    var adv = Model.nextPosition(next.book, next.chapter)
    next.book = adv.book
    next.chapter = adv.chapter
    next.completed = adv.completed
    applyState(next)
    if (openNextInReader && !next.completed) {
      loadChapter(true)
      flickable.contentY = 0
    }
  }

  function undoLastRead() {
    var today = Model.todayKey()
    var todayCount = (stateData.history && stateData.history[today]) ? stateData.history[today] : 0
    if (todayCount <= 0) return
    var next = cloneState()
    next.history[today] = todayCount - 1
    if (next.history[today] <= 0) delete next.history[today]
    if (next.completed) {
      next.completed = false
    } else {
      var prev = Model.prevPosition(next.book, next.chapter)
      next.book = prev.book
      next.chapter = prev.chapter
    }
    next.verse = 0
    applyState(next)
  }

  function setPosition(book, chapter, verse) {
    var next = cloneState()
    var clamped = Model.clampPosition(book, chapter, verse)
    next.book = clamped.book
    next.chapter = clamped.chapter
    next.verse = clamped.verse
    next.completed = false
    applyState(next)
  }

  function toggleBookmarkVerse(verseNum) {
    if (verseNum <= 0) return
    var next = cloneState()
    next.verse = (next.verse === verseNum) ? 0 : verseNum
    applyState(next)
  }

  function setGoal(mode, chaptersPerDay) {
    var next = cloneState()
    next.goalMode = mode
    if (chaptersPerDay !== undefined) next.chaptersPerDay = chaptersPerDay
    applyState(next)
  }

  function resetStartDateToday() {
    var next = cloneState()
    next.startDate = Model.todayKey()
    applyState(next)
  }

  function restartBible() {
    var next = cloneState()
    next.book = 1
    next.chapter = 1
    next.verse = 0
    next.completed = false
    applyState(next)
  }

  function loadChapter(force) {
    var key = stateData.book + ":" + stateData.chapter
    if (!force && key === loadedChapterKey && chapterData) return
    if (fetcher.running && key === requestedChapterKey) return
    chapterData = null
    chapterFailed = false
    requestedChapterKey = key
    fetcher.command = [
      "curl", "-fsS", "--proto", "=https", "--max-time", "15", "--max-filesize", "1000000",
      "-H", "Accept: application/json",
      Model.chapterApiUrl(stateData.book, stateData.chapter)
    ]
    fetcher.running = true
  }

  function openOmawrite() {
    var key = stateData.book + ":" + stateData.chapter
    if (key === loadedChapterKey && chapterData) {
      launchOmawriteWithData(chapterData)
    } else {
      openInOmawriteAfterLoad = true
      loadChapter(true)
    }
  }

  function launchOmawriteWithData(parsed) {
    var md = Model.toMarkdown(parsed, currentBook.name, stateData.chapter)
    if (!md) return
    mdWriter.command = [
      "sh", "-c",
      "mkdir -p \"$HOME/.local/state/omarchy/plugins/jhair.lectura-biblica\" && printf '%s\\n' \"$1\" > \"$HOME/.local/state/omarchy/plugins/jhair.lectura-biblica/capitulo.md\"",
      "_", md
    ]
    mdWriter.running = true
  }

  Component.onCompleted: loader.running = true

  onActiveTabChanged: {
    if (activeTab === "reader") loadChapter(false)
  }

  onPopupOpenChanged: {
    if (popupOpen && !stateLoaded) loader.running = true
    if (popupOpen && activeTab === "reader") loadChapter(false)
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: loader
    command: [
      "sh", "-c",
      "f=\"$HOME/.local/state/omarchy/plugins/jhair.lectura-biblica/state.json\"; [ -f \"$f\" ] && cat \"$f\" || echo '{}'"
    ]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text)
          root.applyState(parsed, false)
        } catch (e) {
          root.applyState(Model.defaultState(), false)
        }
        root.stateLoaded = true
      }
    }
  }

  Process { id: saver }

  Process {
    id: mdWriter
    onExited: (code) => {
      if (code === 0) {
        root.close()
        root.bar.run("omawrite \"$HOME/.local/state/omarchy/plugins/jhair.lectura-biblica/capitulo.md\"")
      }
    }
  }

  Process {
    id: fetcher
    stdout: StdioCollector {
      onStreamFinished: {
        var parsed = Model.parseChapter(text)
        root.chapterData = parsed
        root.chapterFailed = !parsed
        root.loadedChapterKey = parsed ? root.requestedChapterKey : ""
        if (parsed && root.openInOmawriteAfterLoad) {
          root.openInOmawriteAfterLoad = false
          root.launchOmawriteWithData(parsed)
        } else if (!parsed) {
          root.openInOmawriteAfterLoad = false
        }
      }
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barLabel
    tooltipText: strings.t("tooltip") + " · " + currentBook.name + " " + stateData.chapter +
      (stateData.verse > 0 ? (":" + stateData.verse) : "") +
      " (" + stats.completedCount + "/" + stats.totalChapters + ")"
    onPressed: root.popupOpen = !root.popupOpen
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(460))
    contentHeight: popup.fittedContentHeight(mainColumn.implicitHeight)

    Flickable {
      id: flickable
      anchors.fill: parent
      contentWidth: width
      contentHeight: mainColumn.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: mainColumn
        width: flickable.width
        spacing: Style.space(12)

        // Encabezado: pestañas + botón JW.ORG
        Item {
          width: parent.width
          height: Math.max(tabsRow.implicitHeight, jwBtn.height)

          Row {
            id: tabsRow
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)

            ChipButton {
              label: strings.t("tabToday")
              active: root.activeTab === "today"
              onClicked: root.activeTab = "today"
            }
            ChipButton {
              label: strings.t("tabReader")
              active: root.activeTab === "reader"
              onClicked: root.activeTab = "reader"
            }
            ChipButton {
              label: strings.t("tabCalendar")
              active: root.activeTab === "calendar"
              onClicked: root.activeTab = "calendar"
            }
          }

          ChipButton {
            id: jwBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: strings.t("openWeb")
            active: true
            onClicked: {
              root.close()
              root.bar.run("omarchy-launch-or-focus-webapp chrome-wol.jw.org__ " + Model.chapterWebUrl(stateData.book, stateData.chapter))
            }
          }
        }

        // ==================== PESTAÑA: HOY (Opción A) ====================
        Column {
          width: parent.width
          spacing: Style.space(10)
          visible: root.activeTab === "today"

          // Posición actual y estado respecto a la meta
          Item {
            width: parent.width
            height: Math.max(titleCol.implicitHeight, statusBadge.height)

            Column {
              id: titleCol
              anchors.left: parent.left
              anchors.right: statusBadge.left
              anchors.rightMargin: Style.space(8)
              spacing: Style.space(2)

              Line {
                text: stateData.completed
                  ? strings.t("completedBible")
                  : (currentBook.name + " " + stateData.chapter)
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }

              Row {
                spacing: Style.space(8)
                visible: stateData.verse > 0 && !stateData.completed
                Line {
                  width: implicitWidth
                  text: strings.t("bookmarkLabel") + " " + stateData.verse
                  color: Commons.Color.accent
                  font.bold: true
                }
                ChipButton {
                  label: strings.t("clearBookmark")
                  onClicked: root.setPosition(stateData.book, stateData.chapter, 0)
                }
              }
            }

            Rectangle {
              id: statusBadge
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              width: statusTxt.implicitWidth + Style.space(12)
              height: statusTxt.implicitHeight + Style.space(6)
              color: "transparent"
              border.width: 1
              border.color: stats.delta >= 0 ? Commons.Color.accent : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.45)

              Text {
                id: statusTxt
                anchors.centerIn: parent
                textFormat: Text.PlainText
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
                color: stats.delta >= 0 ? Commons.Color.accent : Commons.Color.popups.text
                text: {
                  if (stats.delta === 0) return strings.t("onTrack")
                  var sign = stats.delta > 0 ? "+" : "-"
                  var prefix = stats.delta > 0 ? strings.t("ahead") : strings.t("behind")
                  return prefix + " " + sign + Math.abs(stats.delta) + " " + strings.t("chaptersShort")
                }
              }
            }
          }

          // Progreso de hoy y total
          ProgressRow {
            width: parent.width
            leftLabel: strings.t("todayProgress") + ": " + stats.todayCount + " / " + stats.todayGoal + " " + strings.t("chaptersShort")
            rightLabel: strings.t("streak") + ": " + stats.streak + " " + strings.t("days")
            ratio: Math.min(1, stats.todayCount / Math.max(1, stats.todayGoal))
          }

          ProgressRow {
            width: parent.width
            leftLabel: strings.t("totalProgress") + ": " + stats.completedCount + " / " + stats.totalChapters + " (" + stats.percent + "%)"
            rightLabel: strings.t("remaining") + ": " + stats.remaining
            ratio: Math.min(1, stats.completedCount / stats.totalChapters)
          }

          // Acciones principales
          Flow {
            width: parent.width
            spacing: Style.space(6)

            ChipButton {
              visible: !stateData.completed
              label: strings.t("markRead")
              accent: true
              onClicked: root.markChapterRead(false)
            }
            ChipButton {
              visible: stateData.completed
              label: strings.t("restartPlan")
              accent: true
              onClicked: root.restartBible()
            }
            ChipButton {
              visible: !stateData.completed
              label: strings.t("readHere")
              onClicked: root.activeTab = "reader"
            }
            ChipButton {
              visible: !stateData.completed
              label: strings.t("openOmawrite")
              onClicked: root.openOmawrite()
            }
            ChipButton {
              visible: stats.todayCount > 0
              label: strings.t("undoRead")
              onClicked: root.undoLastRead()
            }
          }

          Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.15)
          }

          // Ajustar posición manual (por si ya va avanzado)
          Column {
            width: parent.width
            spacing: Style.space(6)

            Item {
              width: parent.width
              height: Math.max(bookLbl.implicitHeight, bookNav.height)

              Line {
                id: bookLbl
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                text: strings.t("bookLabel") + ": " + currentBook.name
              }
              Row {
                id: bookNav
                anchors.right: parent.right
                spacing: Style.space(4)
                ChipButton {
                  label: "−"
                  onClicked: root.setPosition(stateData.book - 1, 1, 0)
                }
                ChipButton {
                  label: "+"
                  onClicked: root.setPosition(stateData.book + 1, 1, 0)
                }
              }
            }

            Item {
              width: parent.width
              height: Math.max(chLbl.implicitHeight, chNav.height)

              Line {
                id: chLbl
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                text: strings.t("chapterLabel") + ": " + stateData.chapter + " / " + currentBook.chapters
              }
              Row {
                id: chNav
                anchors.right: parent.right
                spacing: Style.space(4)
                ChipButton {
                  label: "−5"
                  onClicked: root.setPosition(stateData.book, Math.max(1, stateData.chapter - 5), 0)
                }
                ChipButton {
                  label: "−"
                  onClicked: {
                    var prev = Model.prevPosition(stateData.book, stateData.chapter)
                    root.setPosition(prev.book, prev.chapter, 0)
                  }
                }
                ChipButton {
                  label: "+"
                  onClicked: {
                    var nxt = Model.nextPosition(stateData.book, stateData.chapter)
                    if (!nxt.completed) root.setPosition(nxt.book, nxt.chapter, 0)
                  }
                }
                ChipButton {
                  label: "+5"
                  onClicked: root.setPosition(stateData.book, Math.min(currentBook.chapters, stateData.chapter + 5), 0)
                }
              }
            }
          }

          // Meta diaria configurable
          Column {
            width: parent.width
            spacing: Style.space(6)

            Line {
              text: strings.t("goalLabel") + ": " + (
                stateData.goalMode === "year"
                  ? (strings.t("yearPlan") + " (~3.26 " + strings.t("capsPerDay") + ")")
                  : (stateData.chaptersPerDay + " " + strings.t("capsPerDay"))
              )
            }

            Flow {
              width: parent.width
              spacing: Style.space(6)

              Repeater {
                model: [1, 2, 3, 4, 5]
                delegate: ChipButton {
                  required property int modelData
                  label: String(modelData)
                  active: stateData.goalMode === "fixed" && stateData.chaptersPerDay === modelData
                  onClicked: root.setGoal("fixed", modelData)
                }
              }
              ChipButton {
                label: strings.t("yearPlan")
                active: stateData.goalMode === "year"
                onClicked: root.setGoal("year")
              }
            }

            Item {
              width: parent.width
              height: Math.max(startLbl.implicitHeight, resetBtn.height)
              Line {
                id: startLbl
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                text: strings.t("startLabel") + ": " + stateData.startDate + " · " + strings.t("estFinish") + ": " + stats.estFinish
                opacity: 0.8
              }
              ChipButton {
                id: resetBtn
                anchors.right: parent.right
                label: strings.t("resetToday")
                onClicked: root.resetStartDateToday()
              }
            }
          }
        }

        // ==================== PESTAÑA: LECTOR (Opción B) ====================
        Column {
          width: parent.width
          spacing: Style.space(10)
          visible: root.activeTab === "reader"

          Item {
            width: parent.width
            height: Math.max(readerTitle.implicitHeight, readerControls.height)

            Line {
              id: readerTitle
              anchors.left: parent.left
              anchors.right: readerControls.left
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              text: root.chapterData && root.chapterData.title
                ? root.chapterData.title
                : (currentBook.name + " " + stateData.chapter)
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Row {
              id: readerControls
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              ChipButton {
                label: "‹"
                onClicked: {
                  var prev = Model.prevPosition(stateData.book, stateData.chapter)
                  root.setPosition(prev.book, prev.chapter, 0)
                  root.loadChapter(true)
                  flickable.contentY = 0
                }
              }
              ChipButton {
                label: "›"
                onClicked: {
                  var nxt = Model.nextPosition(stateData.book, stateData.chapter)
                  if (!nxt.completed) {
                    root.setPosition(nxt.book, nxt.chapter, 0)
                    root.loadChapter(true)
                    flickable.contentY = 0
                  }
                }
              }
              ChipButton {
                label: strings.t("openOmawrite")
                onClicked: root.openOmawrite()
              }
            }
          }

          Line {
            text: stateData.verse > 0
              ? (strings.t("bookmarkLabel") + " " + stateData.verse + " · " + strings.t("verseHint"))
              : strings.t("verseHint")
            opacity: 0.75
          }

          Line {
            visible: !root.chapterData && !root.chapterFailed
            text: strings.t("loading")
          }

          Column {
            width: parent.width
            spacing: Style.space(6)
            visible: root.chapterFailed

            Line { text: strings.t("loadError") }
            ChipButton {
              label: strings.t("retry")
              onClicked: root.loadChapter(true)
            }
          }

          Repeater {
            model: root.chapterData ? root.chapterData.verses : []
            delegate: Rectangle {
              id: verseBox
              required property var modelData
              readonly property bool isBookmarked: modelData.num > 0 && stateData.verse === modelData.num
              width: mainColumn.width
              height: verseText.implicitHeight + Style.space(6)
              color: isBookmarked
                ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.16)
                : (verseMouse.containsMouse ? Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.06) : "transparent")

              Rectangle {
                visible: verseBox.isBookmarked
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Style.space(3)
                color: Commons.Color.accent
              }

              Text {
                id: verseText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: verseBox.isBookmarked ? Style.space(8) : Style.space(2)
                anchors.rightMargin: Style.space(2)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.italic: modelData.num === 0
                lineHeight: 1.25
                text: modelData.num === 0 ? modelData.text : (modelData.num + "  " + modelData.text)
              }

              MouseArea {
                id: verseMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: modelData.num > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (modelData.num > 0) root.toggleBookmarkVerse(modelData.num)
              }
            }
          }

          Row {
            width: parent.width
            spacing: Style.space(8)
            visible: !!root.chapterData && !stateData.completed

            ChipButton {
              label: strings.t("nextChapter")
              accent: true
              onClicked: root.markChapterRead(true)
            }
          }
        }

        // ==================== PESTAÑA: CALENDARIO ====================
        Column {
          width: parent.width
          spacing: Style.space(10)
          visible: root.activeTab === "calendar"

          Line {
            text: strings.t("last12Weeks") + " · " + strings.t("streak") + ": " + stats.streak + " " + strings.t("days")
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          // Cuadrícula estilo calendario (7 filas L-D x 12 columnas)
          Row {
            spacing: Style.space(4)

            Column {
              spacing: Style.space(3)
              Repeater {
                model: ["L", "M", "X", "J", "V", "S", "D"]
                delegate: Item {
                  required property string modelData
                  width: Style.space(14)
                  height: Style.space(14)
                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData
                    color: Commons.Color.popups.text
                    opacity: 0.65
                    font.family: Style.font.family
                    font.pixelSize: Math.max(9, Style.font.body - 3)
                  }
                }
              }
            }

            Row {
              spacing: Style.space(3)
              Repeater {
                model: root.calendarCols
                delegate: Column {
                  required property var modelData
                  spacing: Style.space(3)
                  Repeater {
                    model: modelData
                    delegate: Rectangle {
                      id: cell
                      required property var modelData
                      width: Style.space(14)
                      height: Style.space(14)
                      visible: !modelData.future
                      border.width: modelData.isToday ? 1 : 0
                      border.color: Commons.Color.popups.text
                      color: {
                        if (modelData.count <= 0) return Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.10)
                        if (modelData.count < stats.todayGoal) return Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.45)
                        return Commons.Color.accent
                      }

                      MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.hoveredDayInfo = modelData.date + " · " + modelData.count + " " + strings.t("chaptersShort")
                        onExited: root.hoveredDayInfo = ""
                      }
                    }
                  }
                }
              }
            }
          }

          Item {
            width: parent.width
            height: Math.max(hoverLbl.implicitHeight, legendRow.height)

            Line {
              id: hoverLbl
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: implicitWidth
              opacity: 0.8
              text: root.hoveredDayInfo ? root.hoveredDayInfo : (strings.t("estFinish") + ": " + stats.estFinish)
            }

            Row {
              id: legendRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Line { width: implicitWidth; text: strings.t("less"); opacity: 0.65 }
              Rectangle {
                width: Style.space(10); height: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.10)
              }
              Rectangle {
                width: Style.space(10); height: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.45)
              }
              Rectangle {
                width: Style.space(10); height: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                color: Commons.Color.accent
              }
              Line { width: implicitWidth; text: strings.t("more"); opacity: 0.65 }
            }
          }

          Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.15)
          }

          ProgressRow {
            width: parent.width
            leftLabel: strings.t("totalProgress") + ": " + stats.completedCount + " / " + stats.totalChapters + " (" + stats.percent + "%)"
            rightLabel: stats.daysElapsed + " " + strings.t("days")
            ratio: Math.min(1, stats.completedCount / stats.totalChapters)
          }
        }
      }
    }
  }

  component Line: Text {
    width: parent ? parent.width : 0
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  component ChipButton: Rectangle {
    id: chip
    property string label: ""
    property bool active: false
    property bool accent: false
    signal clicked()

    width: chipText.implicitWidth + Style.space(12)
    height: chipText.implicitHeight + Style.space(6)
    color: {
      if (chipMouse.containsMouse) return Commons.Color.accent
      if (accent) return Commons.Color.accent
      if (active) return Commons.Color.popups.text
      return Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.10)
    }
    opacity: chipMouse.pressed ? 0.7 : 1

    Text {
      id: chipText
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: chip.label
      color: (chip.active || chip.accent || chipMouse.containsMouse)
        ? Commons.Color.popups.background
        : Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.bold: chip.active || chip.accent
    }

    MouseArea {
      id: chipMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: chip.clicked()
    }
  }

  component ProgressRow: Column {
    id: prog
    property string leftLabel: ""
    property string rightLabel: ""
    property real ratio: 0
    spacing: Style.space(4)

    Item {
      width: prog.width
      height: Math.max(lTxt.implicitHeight, rTxt.implicitHeight)
      Line {
        id: lTxt
        anchors.left: parent.left
        width: implicitWidth
        text: prog.leftLabel
      }
      Line {
        id: rTxt
        anchors.right: parent.right
        width: implicitWidth
        opacity: 0.75
        text: prog.rightLabel
      }
    }

    Rectangle {
      width: prog.width
      height: Style.space(6)
      color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.14)
      Rectangle {
        width: Math.max(0, Math.min(parent.width, parent.width * prog.ratio))
        height: parent.height
        color: Commons.Color.accent
      }
    }
  }
}
