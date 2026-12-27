# Reel · 0.1.0 Beta

[English](README.md) · [Releases](https://github.com/1kom/Reel/releases) · [Fehler melden](https://github.com/1kom/Reel/issues)

Reel ist eine native SwiftUI-App für MP4 und M4V. Sie kann kompatible Video- und Tonspuren unverändert übernehmen oder gezielt neu kodieren.

![Exportbereich mit drei Spuren im dunklen Modus](docs/export-de.png)

## Schnellstart

Für macOS 27 auf Apple Silicon. Reel.app direkt öffnen oder aus dem Release-ZIP in den Programme-Ordner kopieren. Das Original MP4tools kann parallel installiert bleiben. Auf weiteren Macs ist für alle Funktionen Homebrew mit `brew install ffmpeg-full` vorgesehen. Reel sucht ffmpeg, ffprobe und ffplay zuerst in /opt/homebrew/opt/ffmpeg-full/bin, danach in /opt/homebrew/bin und /usr/local/bin. Eine reduzierte FFmpeg-Version kann einzelne Encoder oder Untertitelfilter vermissen lassen.

Die App ist lokal signiert und nicht notarisiert. Wenn der andere Mac das Paket nicht akzeptiert, lässt sich mit den Apple Command Line Tools über `zsh build.command` im Projektordner eine lokale Fassung erstellen. Das Skript baut Reel.app und Reel.zip im übergeordneten Ordner neu.

### MKV zu MP4 ohne Neukodierung

1. Video ins Fenster ziehen oder mit ⌘O öffnen.
2. Unter Vorgaben „Kopieren“ wählen. Danach links die Spuren auswählen. Individuelle Audioausgaben im Menü der Tonspur haben Vorrang. Für eine unveränderte Tonspur dort „Kopieren“ wählen oder die individuellen Haken entfernen.
3. Für zuschaltbare Textuntertitel die Spur links anhaken und rechts „Einbetten“ einstellen. MP4 verwendet dafür mov_text. Bilduntertitel wie PGS erfordern Einbrennen und damit eine Videokodierung.
4. Unten den Ausgabeordner wählen und Export starten. Standardmäßig liegt die neue Datei neben der Quelle. Bei Namenskonflikten wird hochgezählt. Die Lupe in der Auftragsliste zeigt das Ergebnis im Finder.

„Kopieren“ kann bei inkompatiblen Codecs scheitern. „Auto“ übernimmt H.264, HEVC, MPEG-4 Video und AV1 ohne Größenänderung oder Einbrennen. Bei AAC, AC3, EAC3, MP3 und ALAC wird der Ton kopiert. Sonst verwendet die Automatik H.264 beziehungsweise AAC. Die Abspielbarkeit hängt vom Zielgerät ab.

### Weitere Funktionen

- H.264 HW und HEVC HW nutzen Apple VideoToolbox. H.264 ×2 verwendet zwei Software-Durchläufe. Bei einer manuellen Neukodierung sind 5000 kbit/s voreingestellt. Für HDR ist Kopieren vorzuziehen, die Neukodierung verwendet 8-Bit-YUV420.
- V, A und S schalten Spurgruppen um. „Spuren hinzufügen“ ergänzt Ton oder Untertitel. Pro Tonspur sind mehrere Ausgaben möglich. 5.1 erfordert mindestens sechs Eingabekanäle. Die Vorschau erzeugt einen temporären Clip der ersten 15 Sekunden.
- Bei mehreren Dateien gelten die Spurregeln pro Datei. ISO-Sprachcodes wie deu,ger,eng mit Kommas trennen. Leere Felder lassen alle Sprachen zu. „Regeln anwenden“ ersetzt die manuelle Auswahl. Eigene Vorgaben speichern die Regeln und globalen Exportoptionen. Die Geräteprofile sind Ausgangswerte.
- Schneiden akzeptiert Sekunden oder hh:mm:ss. Die Aufteilung nach MB schätzt die Dauer anhand der mittleren Bitrate. Schlüsselbilder begrenzen die Genauigkeit. Verbinden verwendet die Listenreihenfolge und setzt kompatible Spuren voraus. Pixelverhältnis meint die Form eines Pixels, etwa 1:1 oder 4:3.
- Metadaten schreibt eine neue Datei. Bei mehreren Dateien gelten die eingegebenen Werte für alle. Die optionale Suche übermittelt den eingegebenen Suchbegriff an Apple iTunes. Cover lokal als JPEG oder PNG auswählen. Die übrige Verarbeitung erfolgt lokal.
- Die Ordnerüberwachung prüft alle fünf Sekunden neue Dateien auf stabile Größe. Bei längeren Kopierpausen ist ein zu früher Start möglich. Am besten vollständige Dateien in den überwachten Ordner verschieben und ein getrenntes Ziel wählen. Die App muss geöffnet bleiben. Aufträge sind nicht über Neustarts hinweg gespeichert.
- Protokolle und Arbeitsdateien lassen sich in versteckten .reel-Ordnern im Zielverzeichnis behalten. Im Finder mit ⇧⌘. einblenden. Bei langen Aufträgen kann das viel Platz belegen.

## Aus dem Quellcode bauen

Installiere die Apple Command Line Tools mit `xcode-select --install`, falls sie fehlen. Mit Homebrew und dem macOS-27-SDK kannst du die App so erstellen.

```sh
brew install ffmpeg-full
git clone https://github.com/1kom/Reel.git
cd Reel
./build.command
```

Der Build erzeugt `../Reel.app` und `../Reel.zip`. Verwende einen eigenen übergeordneten Ordner, da gleichnamige Ausgaben aktualisiert werden.

## Lizenz und Dank

[GPL Version 3](LICENSE), ausschließlich diese Version. Danke an [EmmGunn Software](https://emmgunn.com/wp/mp4tools-home/) für MP4tools und die öffentlich beschriebenen Arbeitsabläufe. Reel ist ein unabhängiges Projekt. [FFmpeg](https://ffmpeg.org/) wird separat installiert. Weitere Angaben stehen in [NOTICE.md](NOTICE.md).
