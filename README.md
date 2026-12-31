# d-files (vibe.d)
Desktop:  dub run -- --mode=desktop [--root=/pfad] [--port=8080]
Server:   ADMIN_PASSWORD='mindestens-12-Zeichen' dub run -- --mode=server
Erster Login: root. Im Projektordner starten. PDF-Volltextsuche braucht pdftotext.
Server: BIND setzt die Adresse (Standard 127.0.0.1); nur hinter TLS-Reverse-Proxy freigeben.
Mandanten liegen in data/tenants/<name>; ein neuer Mandant entsteht durch Anlegen eines Benutzers (als root).
Optional: plantuml (>= 1.2020.11, PUML-Vorschau), bsdtar aus libarchive (CBR im RAR-Format).
Vorschau: Office/Visio braucht LibreOffice (soffice im PATH), SQLite braucht sqlite3 >= 3.37.
Server-Modus: Office-Vorschau ist aus. Präparierte Dokumente können LibreOffice dazu bringen,
fremde Dateien oder Netzadressen einzubinden. OFFICE_PREVIEW=1 nur setzen, wenn der Dienst isoliert
läuft (Container ohne Netzzugang, je Mandant eine Instanz).
