// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 1kom

import SwiftUI

struct Job: Identifiable {
  let id = UUID()
  let plan: Plan
  init(plan: Plan) { self.plan = plan }
  var state = 0, progress = 0.0, error = "", output: URL?
}
class Model: ObservableObject {
  @Published var preset = ""
  @Published var term = ""
  @Published var tv = false
  @Published var hover = false

  @Published var files = [URL]()
  @Published var tracks = [Track]()
  @Published var s = Settings()
  @Published var mode = "Export"
  @Published var directory: URL?
  @Published var jobs = [Job]()
  @Published var error = ""
  @Published var info = ""
  @Published var paused = false
  @Published var busy = false
  @Published var start = "0"
  @Published var end = "60"
  @Published var size = "700"
  @Published var ratio = "1:1"
  @Published var tags = [String: String]()
  @Published var cover: URL?
  @Published var watch: URL?
  @Published var presets =
    (try? JSONDecoder().decode(
      [String: Settings].self, from: UserDefaults.standard.data(forKey: "presets") ?? Data()))
    ?? [:]
  @Published var results = [[String: Any]]()
  @Published var searching = false
  var active: UUID?, process: Process?, cancelled = false, media: Media?, timer: Timer?,
    seen = Set<URL>(), pending = [URL: Double]()
  func open(_ urls: [URL], add: Bool = false) {
    guard let first = urls.first else { return }
    busy = true
    DispatchQueue.global().async {
      do {
        let all = try (add ? urls : [first]).map { try Media($0) }
        DispatchQueue.main.async {
          self.busy = false
          if add {
            for t in all.flatMap({ $0.tracks })
            where t.kind != "video" && !self.tracks.contains(where: { $0.id == t.id }) {
              var item = t
              item.selected = true
              self.tracks.append(item)
              if t.kind == "subtitle" && self.s.subs == "Off" { self.s.subs = "Mux" }
            }
          } else {
            let m = all[0]
            self.media = m
            self.files = urls
            self.tracks = self.s.apply(m)
            self.tags =
              urls.count == 1
              ? m.metadata.filter {
                [
                  "title", "artist", "date", "genre", "description", "show", "season_number",
                  "episode_sort",
                ].contains($0.key)
              } : [:]
            self.cover = nil
            self.info = String(
              format: "%02d:%02d:%02d   ·   %.1f MB", Int(m.duration) / 3600,
              Int(m.duration) / 60 % 60, Int(m.duration) % 60, m.bytes / 1e6)
            self.end = String(m.duration)
          }
        }
      } catch {
        DispatchQueue.main.async {
          self.busy = false
          self.error = error.localizedDescription
        }
      }
    }
  }
  func pick(_ folder: Bool = false, _ multiple: Bool = false) -> [URL] {
    let p = NSOpenPanel()
    p.canChooseDirectories = folder
    p.canChooseFiles = !folder
    p.allowsMultipleSelection = multiple
    return p.runModal() == .OK ? p.urls : []
  }
  func apply() { if let media { tracks = s.apply(media) } }
  func save(_ name: String) {
    presets[name] = s
    UserDefaults.standard.set(try? JSONEncoder().encode(presets), forKey: "presets")
  }
  func enqueue(_ action: String, watchFile: URL? = nil) {
    let list = watchFile.map { [$0] } ?? files
    guard !list.isEmpty else { return }
    for file in list {
      let single = watchFile == nil && (list.count == 1 || action == "Preview")
      let plan = Plan(
        files: action == "Join" ? list : [file], settings: s, folder: directory, mode: action,
        manual: single ? tracks : nil, start: start, end: end, size: size, ratio: ratio, tags: tags,
        cover: cover)
      jobs.append(Job(plan: plan))
      if ["Preview", "Join"].contains(action) { break }
    }
    next()
  }
  func next() {
    guard !paused, active == nil, let j = jobs.firstIndex(where: { $0.state == 0 }) else { return }
    jobs[j].state = 1
    let job = jobs[j]
    active = job.id
    cancelled = false
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result {
        try job.plan.execute { args, tmp, duration in
          let p = Process()
          let pipe = Pipe()
          p.executableURL = URL(fileURLWithPath: bin + "ffmpeg")
          p.currentDirectoryURL = tmp
          p.arguments =
            [
              "-nostdin", "-hide_banner", "-loglevel", "error", "-nostats", "-progress", "pipe:1",
              "-n",
            ] + args
          p.standardOutput = pipe
          p.standardError = pipe
          try DispatchQueue.main.sync {
            if self.cancelled { throw Problem(tr("Abgebrochen", "Cancelled")) }
            try p.run()
            self.process = p
            if self.paused { p.suspend() }
          }
          var log = ""
          while true {
            let d = pipe.fileHandleForReading.availableData
            if d.isEmpty { break }
            let part = String(decoding: d, as: UTF8.self)
            log += part
            for line in part.split(separator: "\n") where line.hasPrefix("out_time_us=") {
              if let us = Double(line.dropFirst(12)), duration > 0 {
                let progress = max(0, min(0.999, us / 1e6 / duration))
                DispatchQueue.main.async {
                  if let k = self.jobs.firstIndex(where: { $0.id == job.id }) {
                    self.jobs[k].progress = progress
                  }
                }
              }
            }
          }
          p.waitUntilExit()
          if job.plan.settings.keep {
            try? (args.description + "\n" + log).write(
              to: tmp.appendingPathComponent(UUID().uuidString + ".log"), atomically: true,
              encoding: .utf8)
          }
          if DispatchQueue.main.sync(execute: { self.cancelled }) {
            throw Problem(tr("Abgebrochen", "Cancelled"))
          }
          if p.terminationStatus != 0 { throw Problem(String(log.suffix(1800))) }
        }
      }
      DispatchQueue.main.async {
        self.process = nil
        self.active = nil
        if let k = self.jobs.firstIndex(where: { $0.id == job.id }) {
          switch result {
          case .success(let url):
            self.jobs[k].state = 2
            self.jobs[k].output = url
            if job.plan.mode == "Preview" {
              let player = Process()
              player.executableURL = URL(fileURLWithPath: bin + "ffplay")
              player.arguments = ["-autoexit", url.path]
              player.terminationHandler = { _ in try? fm.removeItem(at: url) }
              do { try player.run() } catch { NSWorkspace.shared.open(url) }
            }
          case .failure(let e):
            self.jobs[k].state = 3
            self.jobs[k].error = e.localizedDescription
            if !self.cancelled { self.error = e.localizedDescription }
          }
        }
        self.next()
      }
    }
  }
  func pause() {
    paused.toggle()
    if let p = process, p.isRunning { if paused { p.suspend() } else { p.resume() } }
    if !paused { next() }
  }
  func remove(_ job: Job) {
    if job.id == active {
      cancelled = true
      if let p = process, p.isRunning {
        if paused { p.resume() }
        p.terminate()
      }
    } else {
      jobs.removeAll { $0.id == job.id }
    }
  }
  func scan(_ u: URL) -> [URL] {
    ((try? fm.contentsOfDirectory(
      at: u, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []).filter {
        ["mkv", "mp4", "m4v", "mov", "avi", "ogm", "ts", "webm", "m2ts"].contains(
          $0.pathExtension.lowercased())
      }
  }
  func toggleWatch() {
    if watch != nil {
      timer?.invalidate()
      watch = nil
      return
    }
    guard let u = pick(true).first else { return }
    watch = u
    seen = Set(scan(u))
    pending = [:]
    timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
      guard let self else { return }
      for f in self.scan(u)
      where !self.seen.contains(f)
        && !operations.contains(where: { f.lastPathComponent.contains(" · " + $0) })
      {
        let bytes = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if bytes > 0 && self.pending[f] == Double(bytes) {
          self.enqueue("Export", watchFile: f)
          self.seen.insert(f)
        }
        self.pending[f] = Double(bytes)
      }
    }
  }
  func search(_ term: String, _ tv: Bool) {
    var c = URLComponents(string: "https://itunes.apple.com/search")!
    c.queryItems = [
      "term": term, "entity": tv ? "tvEpisode" : "movie", "country": tr("DE", "US"), "limit": "25",
    ].map { URLQueryItem(name: $0.key, value: $0.value) }
    searching = true
    URLSession.shared.dataTask(with: c.url!) { data, _, err in
      let r = (try? JSONSerialization.jsonObject(with: data ?? Data())) as? [String: Any]
      DispatchQueue.main.async {
        self.searching = false
        self.results = r?["results"] as? [[String: Any]] ?? []
        if self.results.isEmpty {
          self.error = err?.localizedDescription ?? tr("Keine Treffer", "No results")
        }
      }
    }.resume()
  }
}
