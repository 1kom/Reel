// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 1kom

import Foundation

let fm = FileManager.default
let bin =
  ["/opt/homebrew/opt/ffmpeg-full/bin/", "/opt/homebrew/bin/", "/usr/local/bin/"].first {
    fm.isExecutableFile(atPath: $0 + "ffmpeg")
  } ?? "/opt/homebrew/bin/"
struct Problem: LocalizedError {
  let errorDescription: String?
  init(_ s: String) { errorDescription = s }
}
struct Track: Identifiable {
  var file: URL, index: Int, kind: String, codec: String, lang: String, title: String,
    channels: Int, w: Int, h: Int, selected: Bool, outputs: Set<String> = []
  var id: String { "\(file.path)#\(index)" }
  var detail: String {
    kind == "video" ? "\(w) × \(h)" : kind == "audio" ? "\(channels) Ch" : "Text / CC"
  }
  var bitmap: Bool { ["hdmv_pgs_subtitle", "dvd_subtitle", "dvb_subtitle"].contains(codec) }
}
struct Media {
  var file: URL, tracks: [Track], duration: Double, bytes: Double, metadata: [String: String]
  init(_ url: URL) throws {
    file = url
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: bin + "ffprobe")
    p.arguments = ["-v", "error", "-show_streams", "-show_format", "-of", "json", url.path]
    p.standardOutput = pipe
    try p.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    let format = obj?["format"] as? [String: Any]
    metadata = format?["tags"] as? [String: String] ?? [:]
    duration = Double(format?["duration"] as? String ?? "") ?? 0
    bytes = Double(format?["size"] as? String ?? "") ?? 0
    tracks = (obj?["streams"] as? [[String: Any]] ?? []).compactMap { s in
      guard let k = s["codec_type"] as? String, ["audio", "video", "subtitle"].contains(k),
        let i = s["index"] as? Int, (s["disposition"] as? [String: Int])?["attached_pic"] != 1
      else { return nil }
      let tags = s["tags"] as? [String: Any]
      return Track(
        file: url, index: i, kind: k, codec: s["codec_name"] as? String ?? "?",
        lang: tags?["language"] as? String ?? "und", title: tags?["title"] as? String ?? "",
        channels: s["channels"] as? Int ?? 0, w: s["width"] as? Int ?? 0,
        h: s["height"] as? Int ?? 0, selected: k != "subtitle")
    }
    if tracks.isEmpty {
      throw Problem(
        tr("Keine lesbaren Spuren in ", "No readable tracks in ") + url.lastPathComponent)
    }
  }
}
let sounds = ["Auto", "Copy", "AAC 2.0", "AAC 5.1", "AC3 5.1"]
struct Settings: Codable {
  var video = "Auto", audio = "Auto", subs = "Off", ext = "mp4", width = "", rate = "5000",
    level = "Auto", languages = "", subLang = "", first = false, fast = true, keep = false
  func apply(_ m: Media) -> [Track] {
    var t = m.tracks
    var seen = Set<String>()
    for i in t.indices {
      let k = t[i].kind
      let list = (k == "audio" ? languages : subLang).lowercased().split(separator: ",").map {
        $0.trimmingCharacters(in: .whitespaces)
      }
      t[i].selected =
        k == "video"
        ? !seen.contains(k)
        : (list.isEmpty || list.contains(t[i].lang.lowercased()))
          && (k == "audio"
            ? !first || !seen.contains(k) : subs != "Off" && (subs != "Burn" || !seen.contains(k)))
      if t[i].selected { seen.insert(k) }
    }
    return t
  }
}
func tr(_ de: String, _ en: String) -> String {
  (UserDefaults.standard.string(forKey: "ui")
    ?? (Locale.preferredLanguages.first?.hasPrefix("de") == true ? "DE" : "EN")) == "DE" ? de : en
}
let operations = ["Export", "Extract", "Trim", "Split", "Join", "PAR", "Tags", "Preview"]
struct Plan {
  var files: [URL], settings: Settings, folder: URL?, mode: String, manual: [Track]? = nil
  var start = "0", end = "60", size = "700", ratio = "1:1", tags: [String: String] = [:],
    cover: URL?
  func execute(_ run: ([String], URL, Double) throws -> Void) throws -> URL {
    let source = files[0]
    let m = try Media(source)
    let s = settings
    let tracks = (manual ?? s.apply(m)).filter { $0.selected }
    let base = source.deletingPathExtension().lastPathComponent
    let parent =
      mode == "Preview" ? fm.temporaryDirectory : (folder ?? source.deletingLastPathComponent())
    let tmp = parent.appendingPathComponent(".reel-" + UUID().uuidString)
    try fm.createDirectory(at: tmp, withIntermediateDirectories: false)
    defer { if !s.keep || mode == "Preview" { try? fm.removeItem(at: tmp) } }
    var sources = [source]
    for t in tracks where !sources.contains(t.file) { sources.append(t.file) }
    func ref(_ t: Track) -> String { "\(sources.firstIndex(of:t.file) ?? 0):\(t.index)" }
    var a = sources.flatMap { ["-i", $0.path] }
    let out = tmp.appendingPathComponent("result." + s.ext)
    var result = out
    let copy = [
      "-map", "0:v?", "-map", "0:a?", "-map", "0:s?", "-c", "copy", "-c:s",
      m.tracks.contains { $0.kind == "subtitle" && $0.codec != "mov_text" } ? "mov_text" : "copy",
    ]
    let invalid = Problem(tr("Auswahl oder Eingabe prüfen.", "Check selection or input."))
    var duration = m.duration
    switch mode {
    case "Extract":
      guard !tracks.isEmpty else { throw invalid }
      result = tmp.appendingPathComponent("Tracks")
      try fm.createDirectory(at: result, withIntermediateDirectories: false)
      for (i, t) in tracks.enumerated() {
        let ext =
          [
            "aac": "aac", "ac3": "ac3", "eac3": "eac3", "subrip": "srt", "ass": "ass", "mp3": "mp3",
            "flac": "flac", "h264": "h264", "hevc": "hevc", "mov_text": "srt",
            "hdmv_pgs_subtitle": "sup",
          ][t.codec] ?? (t.kind == "audio" ? "mka" : "mkv")
        try run(
          [
            "-i", t.file.path, "-map", "0:\(t.index)", "-c", t.codec == "mov_text" ? "srt" : "copy",
            result.appendingPathComponent("\(i+1)-\(t.kind)." + ext).path,
          ], tmp, duration)
      }
    case "Trim":
      func seconds(_ x: String) throws -> Double {
        var n = 0.0
        for part in x.split(separator: ":") {
          guard let v = Double(part), v >= 0, v.isFinite else { throw invalid }
          n = n * 60 + v
        }
        return n
      }
      let begin = try seconds(start)
      duration = try seconds(end) - begin
      guard duration > 0 else { throw invalid }
      a = ["-ss", String(begin)] + a + ["-t", String(duration)] + copy
    case "Split":
      guard let mb = Double(size), mb > 0, m.bytes > 0, duration > 0 else { throw invalid }
      result = tmp.appendingPathComponent("Segments")
      try fm.createDirectory(at: result, withIntermediateDirectories: false)
      a +=
        copy + [
          "-f", "segment", "-segment_format", "mp4", "-segment_time",
          String(duration * mb * 1e6 / m.bytes), "-reset_timestamps", "1",
          result.appendingPathComponent("Part-%04d." + s.ext).path,
        ]
      try run(a, tmp, duration)
    case "Join":
      guard files.count > 1 else { throw invalid }
      var list = ""
      for (i, file) in files.enumerated() {
        let other = try Media(file)
        guard
          other.tracks.map({ [$0.codec, $0.detail] }) == m.tracks.map({ [$0.codec, $0.detail] })
        else { throw Problem(tr("Spuren passen nicht zusammen.", "Track layouts do not match.")) }
        if i > 0 { duration += other.duration }
        try fm.createSymbolicLink(
          at: tmp.appendingPathComponent("clip\(i)"), withDestinationURL: file)
        list += "file clip\(i)\n"
      }
      try list.write(to: tmp.appendingPathComponent("list.txt"), atomically: true, encoding: .utf8)
      a = ["-f", "concat", "-i", "list.txt"] + copy
    case "PAR":
      let r = ratio.split(separator: ":").compactMap { Int($0) }
      guard r.count == 2, r.allSatisfy({ 1...65535 ~= $0 }),
        let v = m.tracks.first(where: { $0.kind == "video" })
      else { throw invalid }
      a += copy + ["-aspect", "\(v.w*r[0]):\(v.h*r[1])"]
      if ["h264", "hevc"].contains(v.codec) {
        a += ["-bsf:v:0", "\(v.codec)_metadata=sample_aspect_ratio=\(r[0])/\(r[1])"]
      }
    case "Tags":
      if let cover {
        a += [
          "-i", cover.path, "-map", "0:V", "-map", "0:a?", "-map", "0:s?", "-map", "1:v:0", "-c",
          "copy", "-disposition:v:\(m.tracks.filter{$0.kind=="video"}.count)", "attached_pic",
        ]
      } else {
        a += copy
      }
      for (k, v) in tags where !v.isEmpty { a += ["-metadata", k + "=" + v] }
    default:
      let videos = tracks.filter { $0.kind == "video" }
      let subs = tracks.filter { $0.kind == "subtitle" }
      guard let video = videos.first else {
        throw Problem(tr("Videospur auswählen.", "Select a video track."))
      }
      if videos.count > 1 && s.subs == "Burn" && !subs.isEmpty {
        throw Problem(
          tr("Zum Einbrennen eine Videospur wählen.", "Select one video track for burning."))
      }
      let burn = s.subs == "Burn" && !subs.isEmpty
      if burn && (subs.count > 1 || s.video == "Copy") {
        throw Problem(
          tr(
            "Einbrennen erfordert genau einen Untertitel und Videokodierung.",
            "Burning requires one subtitle and video encoding."))
      }
      var filters = [String]()
      var map = ref(video)
      if burn, let t = subs.first {
        if t.bitmap {
          a += ["-filter_complex", "[\(map)][\(ref(t))]overlay[burned]"]
          map = "[burned]"
        } else {
          let file = "caption." + t.file.pathExtension.filter { $0.isLetter || $0.isNumber }
          try fm.createSymbolicLink(
            at: tmp.appendingPathComponent(file), withDestinationURL: t.file)
          let idx = try Media(t.file).tracks.filter { $0.kind == "subtitle" && $0.index < t.index }
            .count
          filters.append("subtitles=\(file):si=\(idx)")
        }
      }
      if !s.width.isEmpty && s.video != "Copy" {
        guard let w = Int(s.width), w >= 2, w % 2 == 0 else { throw invalid }
        filters.append("scale='min(iw,\(w))':-2")
      }
      let passthrough =
        s.video == "Copy"
        || (s.video == "Auto" && !burn && filters.isEmpty
          && ["h264", "hevc", "mpeg4", "av1"].contains(video.codec))
      let codec =
        passthrough
        ? "copy"
        : (["H.264 HW": "h264_videotoolbox", "HEVC HW": "hevc_videotoolbox", "HEVC": "libx265"][
          s.video] ?? "libx264")
      a += ["-map", map, "-c:v", codec]
      for extra in videos.dropFirst() {
        if passthrough && s.video == "Auto"
          && !["h264", "hevc", "mpeg4", "av1"].contains(extra.codec)
        {
          throw invalid
        }
        a += ["-map", ref(extra)]
      }
      if !filters.isEmpty {
        if map == "[burned]", let i = a.firstIndex(of: "-filter_complex") {
          a[i + 1] = a[i + 1].replacingOccurrences(
            of: "overlay[", with: "overlay," + filters.joined(separator: ",") + "[")
        } else {
          a += ["-vf", filters.joined(separator: ",")]
        }
      }
      if !passthrough {
        guard let rate = Int(s.rate), rate > 0 else { throw invalid }
        a += ["-b:v", "\(rate)k", "-pix_fmt", "yuv420p"]
        if s.level != "Auto" && codec == "libx264" { a += ["-level:v", s.level] }
      }
      if codec.contains("hevc") || codec == "libx265" || (passthrough && video.codec == "hevc") {
        a += ["-tag:v:0", "hvc1"]
      }
      if mode == "Preview" {
        duration = min(15, duration)
        a += ["-t", "15"]
      }
      if s.video == "H.264 ×2" {
        try run(a + ["-pass", "1", "-an", "-f", "null", "-"], tmp, duration)
        a += ["-pass", "2"]
      }
      var n = 0
      for t in tracks where t.kind == "audio" {
        for choice in sounds
        where t.outputs.isEmpty ? choice == s.audio : t.outputs.contains(choice) {
          let c =
            choice == "Auto"
            ? (["aac", "ac3", "eac3", "mp3", "alac"].contains(t.codec)
              ? "Copy" : (t.channels >= 6 ? "AAC 5.1" : "AAC 2.0")) : choice
          let six = c.contains("5.1")
          guard !six || t.channels >= 6 else {
            throw Problem(
              tr("5.1 benötigt mindestens sechs Quellkanäle.", "5.1 requires six source channels."))
          }
          a += [
            "-map", ref(t), "-c:a:\(n)",
            c == "Copy" ? "copy" : (c.hasPrefix("AC3") ? "ac3" : "aac"),
          ]
          if c != "Copy" {
            a += ["-ac:a:\(n)", six ? "6" : "2", "-b:a:\(n)", six ? "448k" : "192k"]
          }
          if !t.lang.isEmpty { a += ["-metadata:s:a:\(n)", "language=" + t.lang] }
          n += 1
        }
      }
      if s.subs == "Mux" {
        for (i, t) in subs.enumerated() {
          if t.bitmap {
            throw Problem(tr("Bilduntertitel bitte einbrennen.", "Please burn bitmap subtitles."))
          }
          a += [
            "-map", ref(t), "-c:s:\(i)", "mov_text", "-metadata:s:s:\(i)", "language=" + t.lang,
          ]
        }
      }
    }
    if result == out {
      if s.fast { a += ["-movflags", "+faststart"] }
      try run(a + ["-f", "mp4", out.path], tmp, duration)
      _ = try Media(out)
    }
    var i = 1
    while true {
      let name = base + " · " + mode + (i == 1 ? "" : " \(i)") + (result == out ? "." + s.ext : "")
      let target = parent.appendingPathComponent(name)
      if !fm.fileExists(atPath: target.path) {
        try fm.moveItem(at: result, to: target)
        return target
      }
      i += 1
    }
  }
}
