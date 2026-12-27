// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 1kom

import SwiftUI

@main struct Reel: App {
  @StateObject var m = Model()
  var body: some Scene {
    Window("Reel", id: "main") {
      Studio(m: m).frame(minWidth: 1010, minHeight: 680).onOpenURL { m.open([$0]) }
    }
    .defaultSize(width: 1170, height: 780)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button(tr("Öffnen …", "Open …")) {
          m.open(m.pick(false, true))
          if m.mode == "Queue" { m.mode = "Export" }
        }.keyboardShortcut("o")
      }
    }
  }
}
func name(_ key: String) -> String {
  let d = [
    "Export": "Export", "Extract": "Extrahieren", "Trim": "Schneiden", "Split": "Teilen",
    "Join": "Verbinden", "PAR": "Pixelverhältnis", "Tags": "Metadaten", "Preview": "Vorschau",
    "Queue": "Aufträge", "Copy": "Kopieren", "Off": "Aus", "Burn": "Einbrennen", "Mux": "Einbetten",
    "title": "Titel", "artist": "Interpret", "date": "Jahr", "genre": "Genre",
    "description": "Beschreibung", "show": "Serie", "season_number": "Staffel",
    "episode_sort": "Episode",
  ]
  return tr(
    d[key] ?? key,
    [
      "PAR": "Pixel aspect", "Tags": "Metadata", "season_number": "Season",
      "episode_sort": "Episode",
    ][key] ?? key.prefix(1).uppercased() + key.dropFirst())
}
let icons = [
  "square.and.arrow.up", "square.stack.3d.up", "scissors", "rectangle.split.3x1", "link",
  "aspectratio", "tag", "play", "list.bullet.rectangle",
]
struct Studio: View {
  @ObservedObject var m: Model
  @AppStorage("ui") var lang = tr("DE", "EN")
  var body: some View {
    NavigationSplitView {
      sidebar
    } detail: {
      detail
    }
    .alert("Reel", isPresented: Binding(get: { !m.error.isEmpty }, set: { _ in m.error = "" })) {
      Button("OK") { m.error = "" }
    } message: {
      Text(m.error)
    }
  }
  var sidebar: some View {
    VStack {
      List(selection: Binding<String?>(get: { m.mode }, set: { if let v = $0 { m.mode = v } })) {
        Section(tr("Werkzeuge", "Tools")) {
          ForEach(
            ["Export", "Extract", "Trim", "Split", "Join", "PAR", "Tags", "Queue"], id: \.self
          ) { k in
            Label(name(k), systemImage: icons[operations.firstIndex(of: k) ?? 8]).tag(k).badge(
              k == "Queue" ? m.jobs.count : 0)
          }
        }
      }
      Spacer()
      VStack(alignment: .leading, spacing: 12) {
        Button {
          m.toggleWatch()
        } label: {
          Label(
            m.watch == nil
              ? tr("Ordner überwachen", "Watch folder")
              : tr("Überwachung stoppen", "Stop watching"), systemImage: "folder.badge.gearshape")
        }.buttonStyle(.plain)
        if let watch = m.watch {
          Text(watch.lastPathComponent).foregroundStyle(.green).lineLimit(1)
        }
        Picker("", selection: $lang) {
          Text("DE").tag("DE")
          Text("EN").tag("EN")
        }.labelsHidden().pickerStyle(.segmented)
      }.padding()
    }.navigationSplitViewColumnWidth(min: 185, ideal: 205)
  }
  var detail: some View {
    VStack(spacing: 0) {
      if m.mode == "Queue" {
        queue
      } else {
        if m.files.isEmpty {
          welcome
        } else {
          HStack {
            VStack(alignment: .leading, spacing: 5) {
              Text(m.files[0].lastPathComponent).font(.title2.bold()).lineLimit(1).truncationMode(
                .middle)
              Text(
                m.info + "   ·   \(m.files.count) "
                  + (m.files.count == 1 ? tr("Datei", "file") : tr("Dateien", "files"))
              ).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            if m.busy { ProgressView().controlSize(.small) }
            Button {
              m.enqueue("Preview")
            } label: {
              Label(name("Preview"), systemImage: "play.fill")
            }
          }.padding()
          Divider()
          HSplitView {
            VStack(spacing: 0) {
              if ["Export", "Extract"].contains(m.mode) && m.files.count == 1 {
                trackList
              } else {
                fileList
              }
            }.frame(minWidth: 373, maxWidth: .infinity, maxHeight: .infinity)
            options.frame(minWidth: 330, idealWidth: 370, maxWidth: 440)
          }
        }
        Divider()
        HStack {
          Button {
            if let u = m.pick(true).first { m.directory = u }
          } label: {
            Label(
              m.directory?.lastPathComponent ?? tr("Quellordner", "Source folder"),
              systemImage: "folder")
          }.help(m.directory?.path ?? "")
          if m.directory != nil {
            Button {
              m.directory = nil
            } label: {
              Image(systemName: "xmark.circle")
            }.buttonStyle(.plain)
          }
          Spacer()
          if let j = m.jobs.first(where: { $0.state == 1 }) {
            ProgressView(value: j.progress).frame(width: 100)
          }
          Button {
            m.mode = "Queue"
          } label: {
            Label("\(m.jobs.count)", systemImage: "list.bullet.rectangle")
          }
          Button {
            m.enqueue(m.mode)
            m.mode = "Queue"
          } label: {
            Label(name(m.mode), systemImage: "arrow.right.circle.fill")
          }.buttonStyle(.borderedProminent).controlSize(.large).disabled(m.files.isEmpty || m.busy)
        }.padding()
      }
    }
    .navigationTitle(name(m.mode))
    .toolbar {
      ToolbarItem {
        Button {
          m.open(m.pick(false, true))
          if m.mode == "Queue" { m.mode = "Export" }
        } label: {
          Label(tr("Öffnen", "Open"), systemImage: "folder.badge.plus")
        }.disabled(m.busy)
      }
      ToolbarItem {
        Menu {
          profiles
        } label: {
          Label(tr("Vorgaben", "Presets"), systemImage: "slider.horizontal.3")
        }
      }
    }
    .overlay {
      if m.hover { RoundedRectangle(cornerRadius: 16).stroke(Color.accentColor, lineWidth: 4) }
    }
    .dropDestination(for: URL.self) { urls, _ in
      m.open(urls)
      m.mode = "Export"
      return true
    } isTargeted: {
      m.hover = $0
    }
  }
  var welcome: some View {
    VStack(spacing: 17) {
      Image(systemName: "film.stack.fill").font(.system(size: 72)).foregroundStyle(.white).frame(
        width: 124, height: 124
      ).background(
        LinearGradient(
          colors: [.cyan, .blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing),
        in: RoundedRectangle(cornerRadius: 30)
      ).shadow(color: .blue.opacity(0.2), radius: 20, y: 9)
      Text(tr("Videos hier ablegen", "Drop videos here")).font(.largeTitle.bold())
      Text(
        tr(
          "Spuren auswählen, verlustfrei kopieren oder neu kodieren.",
          "Select tracks, copy losslessly or re-encode.")
      ).foregroundStyle(.secondary)
      Button(tr("Dateien auswählen …", "Choose files …")) { m.open(m.pick(false, true)) }
        .controlSize(.large).buttonStyle(.borderedProminent)
      if m.busy { ProgressView() }
      if !fm.isExecutableFile(atPath: bin + "ffprobe") {
        Text("brew install ffmpeg-full").textSelection(.enabled)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(
      RadialGradient(
        colors: [.blue.opacity(0.09), .clear], center: .center, startRadius: 20, endRadius: 400))
  }
  @ViewBuilder var profiles: some View {
    ForEach(["Auto", "Copy", "Apple TV", "iPhone", "iPad", "PS3"], id: \.self) { key in
      Button(name(key)) {
        var s = Settings()
        if key == "Copy" {
          s.video = "Copy"
          s.audio = "Copy"
        } else if key != "Auto" {
          s.ext = key == "PS3" ? "mp4" : "m4v"
          s.audio = "AAC 2.0"
          s.video = "H.264"
          s.width = key == "iPhone" ? "1280" : "1920"
          s.level = "4.1"
        }
        m.s = s
        m.apply()
      }
    }
    Divider()
    ForEach(m.presets.keys.sorted(), id: \.self) { key in
      Button(key) {
        m.s = m.presets[key]!
        m.apply()
      }
    }
  }
  var trackList: some View {
    VStack {
      HStack {
        ForEach(["video", "audio", "subtitle"], id: \.self) { k in
          Button(String(k.prefix(1)).uppercased()) {
            let on = m.tracks.contains { $0.kind == k && !$0.selected }
            for i in m.tracks.indices where m.tracks[i].kind == k { m.tracks[i].selected = on }
          }.help(k)
        }
        Spacer()
        Button(tr("Spuren hinzufügen", "Add tracks")) { m.open(m.pick(false, true), add: true) }
      }.padding()
      List($m.tracks) { $t in
        HStack(spacing: 12) {
          Toggle("", isOn: $t.selected).labelsHidden().toggleStyle(.checkbox)
          Image(
            systemName: t.kind == "video"
              ? "film" : t.kind == "audio" ? "waveform" : "captions.bubble"
          ).foregroundStyle(
            t.kind == "video" ? Color.blue : t.kind == "audio" ? Color.teal : Color.orange
          ).font(.title2).frame(width: 28)
          VStack(alignment: .leading, spacing: 4) {
            Text(t.codec.uppercased() + "   " + (t.kind == "subtitle" ? "" : t.detail)).font(
              .headline)
            Text(t.title.isEmpty ? t.file.lastPathComponent : t.title).foregroundStyle(.secondary)
              .lineLimit(1).truncationMode(.middle)
          }
          Spacer()
          if t.kind != "video" {
            TextField("ISO", text: $t.lang).frame(width: 42).textFieldStyle(.roundedBorder)
          }
          if t.kind == "audio" {
            Menu {
              ForEach(Array(sounds.dropFirst()), id: \.self) { v in
                Toggle(
                  name(v),
                  isOn: Binding(
                    get: { t.outputs.contains(v) },
                    set: { on in if on { t.outputs.insert(v) } else { t.outputs.remove(v) } })
                ).disabled(v.contains("5.1") && t.channels < 6)
              }
            } label: {
              Text(
                t.outputs.isEmpty ? name(m.s.audio) : t.outputs.sorted().joined(separator: " + "))
            }.fixedSize()
          }
        }.padding(.vertical, 8)
      }
    }
  }
  var fileList: some View {
    VStack {
      if m.files.count > 1 {
        Text(
          tr(
            "Stapel · Für jede Datei gelten die aktuellen Regeln.",
            "Batch · Current rules apply to each file.")
        ).foregroundStyle(.secondary).padding()
      }
      List(Array(m.files.enumerated()), id: \.offset) { i, u in
        HStack {
          Text("\(i+1)").foregroundStyle(.secondary)
          Text(u.lastPathComponent).lineLimit(2)
          Spacer()
          Button {
            m.open([u])
          } label: {
            Image(systemName: "square.and.pencil")
          }.help(tr("Einzeln öffnen", "Open separately"))
          if i > 0 {
            Button {
              var a = m.files
              a.swapAt(i, i - 1)
              m.open(a)
            } label: {
              Image(systemName: "arrow.up")
            }
          }
        }.padding(.vertical, 6)
      }
    }
  }
  func picker(_ label: String, _ value: Binding<String>, _ choices: [String]) -> some View {
    Picker(label, selection: value) { ForEach(choices, id: \.self) { k in Text(name(k)).tag(k) } }
  }
  var options: some View {
    Form {
      Section(name(m.mode)) {
        if m.mode != "Extract" { picker("Container", $m.s.ext, ["mp4", "m4v"]) }
        switch m.mode {
        case "Export":
          picker(
            "Video", $m.s.video,
            ["Auto", "Copy", "H.264 HW", "HEVC HW", "H.264", "H.264 ×2", "HEVC"])
          if m.s.video != "Copy" {
            TextField("kbit/s", text: $m.s.rate)
            TextField(tr("Max. Breite", "Max width"), text: $m.s.width, prompt: Text("px"))
            picker("AVC Level", $m.s.level, ["Auto", "3.1", "4.0", "4.1", "4.2", "5.1"]).disabled(
              m.s.video.contains("HW") || m.s.video.contains("HEVC"))
          }
          picker("Audio", $m.s.audio, sounds)
          picker(tr("Untertitel", "Subtitles"), $m.s.subs, ["Off", "Mux", "Burn"])
          if m.files.count == 1
            && m.tracks.contains(where: { $0.kind == "subtitle" && $0.selected })
            && m.s.subs == "Off"
          {
            Text(tr("Ausgewählte Untertitel sind deaktiviert.", "Selected subtitles are disabled."))
              .foregroundStyle(.orange)
          }
          if m.files.count == 1
            && !m.tracks.contains(where: { $0.kind == "subtitle" && $0.selected })
            && m.s.subs != "Off"
          {
            Text(tr("Links eine Untertitelspur auswählen.", "Select a subtitle track on the left."))
              .foregroundStyle(.orange)
          }
          Text(
            tr(
              "Auto kopiert kompatible Spuren. Breitenvorgabe und Einbrennen erzwingen Videokodierung. Ton pro Spur im Menü links wählen.",
              "Auto copies compatible tracks. A width limit or burning subtitles forces encoding. Select audio outputs in each track menu."
            )
          ).font(.caption).foregroundStyle(.secondary)
        case "Trim":
          TextField("Start", text: $m.start)
          TextField(tr("Ende", "End"), text: $m.end)
          Text(
            tr(
              "Sekunden oder hh:mm:ss. Schnitt an Schlüsselbildern.",
              "Seconds or hh:mm:ss. Cuts align to keyframes."))
        case "Split":
          TextField("≈ MB", text: $m.size)
          Text(
            tr(
              "Schätzung nach mittlerer Bitrate und Schlüsselbildern.",
              "Estimate based on average bitrate and keyframes."))
        case "Join":
          Text(
            tr(
              "Dateien mit identischen Spurformaten in Listenreihenfolge verbinden.",
              "Join files with matching track formats in list order."))
        case "PAR": TextField("W:H", text: $m.ratio)
        case "Tags": metadata
        default: Text(tr("Eine Datei pro gewählter Spur.", "One file per selected track."))
        }
      }
      if ["Export", "Extract"].contains(m.mode) {
        Section(tr("Spurregeln", "Track rules")) {
          TextField("Audio", text: $m.s.languages, prompt: Text("deu,eng"))
          TextField(tr("Untertitel", "Subtitles"), text: $m.s.subLang, prompt: Text("deu"))
          Toggle(tr("Nur erste passende Tonspur", "First matching audio only"), isOn: $m.s.first)
          Button(tr("Regeln anwenden", "Apply rules")) { m.apply() }
          HStack {
            TextField(tr("Vorgabename", "Preset name"), text: $m.preset)
            Button(tr("Sichern", "Save")) {
              m.save(m.preset)
              m.preset = ""
            }.disabled(m.preset.isEmpty)
          }
        }
      }
      Section {
        Toggle("Fast Start", isOn: $m.s.fast)
        Toggle(
          tr("Protokolle & temporäre Dateien behalten", "Keep logs & temporary files"),
          isOn: $m.s.keep)
      }
    }.formStyle(.grouped)
  }
  @ViewBuilder var metadata: some View {
    Toggle(tr("TV-Folgen", "TV episodes"), isOn: $m.tv)
    HStack {
      TextField("Apple iTunes", text: $m.term)
      Button(tr("Suchen", "Search")) { m.search(m.term, m.tv) }.disabled(
        m.term.isEmpty || m.searching)
    }
    if !m.results.isEmpty {
      Menu(tr("Treffer übernehmen", "Use result")) {
        ForEach(m.results.indices, id: \.self) { i in
          let item = m.results[i]
          Button(item["trackName"] as? String ?? "?") {
            for (k, v) in [
              "title": "trackName", "artist": "artistName", "date": "releaseDate",
              "genre": "primaryGenreName", "description": "longDescription",
              "show": "collectionName",
            ] {
              if let val = item[v] as? String { m.tags[k] = val }
            }
            if m.tv, let n = item["trackNumber"] as? Int { m.tags["episode_sort"] = String(n) }
          }
        }
      }
    }
    ForEach(
      ["title", "artist", "date", "genre", "description", "show", "season_number", "episode_sort"],
      id: \.self
    ) { k in
      TextField(
        name(k), text: Binding(get: { m.tags[k] ?? "" }, set: { m.tags[k] = $0 }), axis: .vertical)
    }
    Button(m.cover?.lastPathComponent ?? tr("Cover wählen …", "Choose artwork …")) {
      m.cover = m.pick().first
    }
  }
  var queue: some View {
    VStack {
      HStack {
        Button {
          m.pause()
        } label: {
          Label(
            m.paused ? tr("Fortsetzen", "Resume") : tr("Pause", "Pause"),
            systemImage: m.paused ? "play" : "pause")
        }
        Spacer()
        Button(tr("Abgeschlossene entfernen", "Clear finished")) {
          m.jobs.removeAll { $0.state >= 2 }
        }
      }.padding()
      List(m.jobs) { j in
        HStack {
          Image(
            systemName: [
              "clock", "gearshape.2", "checkmark.circle.fill", "exclamationmark.triangle.fill",
            ][j.state]
          ).font(.title2).foregroundStyle([Color.secondary, .blue, .green, .orange][j.state])
          VStack(alignment: .leading, spacing: 6) {
            Text(j.plan.files[0].lastPathComponent).font(.headline)
            Text(name(j.plan.mode)).foregroundStyle(.secondary)
            if j.state == 1 { ProgressView(value: j.progress) }
            if j.state == 3 { Text(j.error).font(.caption).textSelection(.enabled) }
          }
          Spacer()
          if let u = j.output {
            Button {
              NSWorkspace.shared.activateFileViewerSelecting([u])
            } label: {
              Image(systemName: "magnifyingglass")
            }
          }
          Button {
            m.remove(j)
          } label: {
            Image(systemName: "xmark")
          }
        }.padding(9)
      }.overlay {
        if m.jobs.isEmpty {
          ContentUnavailableView(tr("Keine Aufträge", "No jobs"), systemImage: "tray")
        }
      }
    }
  }
}
