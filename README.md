# Angel-Simulator: Fang die Fische

Ein eigenständiges, sofort spielbares Roblox-Angelspiel für das Konto **toroaas** (Tobi).
Auf Deutsch, für Kinder und Jugendliche, allein oder mit Freunden spielbar.

- **Experience:** noch nicht veröffentlicht (siehe Abschnitt „Veröffentlichungsstand“)
- **Universe-ID:** folgt · **Place-ID:** folgt

## Spielprinzip

1. Du spawst am Hub eines bunten Angelteichs. Vier Stege führen zu vier Angelplätzen:
   **Teich** (offen), **Fluss**, **Ozean** und **Tiefsee**.
2. Lauf ans Ende eines Stegs und drücke **E** („Angel auswerfen“). Nach kurzer Wartezeit
   zappelt die Pose, ein „BISS!“-Fenster erscheint. Klick schnell auf **JETZT KLICKEN!**
   oder drücke **E / Leertaste** – und der Fisch ist gefangen.
3. Fische landen in deiner Tasche (am Anfang 8 Plätze). Am **goldenen Fisch-Stand** am Hub
   verkaufst du alle Fische mit einem Griff für Coins.
4. Im **Shop** (Knopf unten links, Taste **B** oder am Shop-Stand) kaufst du Upgrades und
   schaltest weitere Angelplätze frei.
5. Seltene Fische sind mehr wert – und in Fluss, Ozean und Tiefsee gibt es deutlich bessere
   Fische. Der Fortschritt wird automatisch gespeichert.

### Seltenheiten

| Seltenheit | Farbe | Basiswert (Teich) |
| --- | --- | --- |
| Gewöhnlich | Hellgrau | 8 Coins |
| Selten | Grün | 22 Coins |
| Episch | Blau | 65 Coins |
| Legendär | Gold | 180 Coins |
| Mythisch | Violett | 600 Coins |

Der Wert eines Fischs = Basiswert × Wert-Faktor des Angelplatzes.

### Angelplätze (4) und Fische (20 Arten)

| Angelplatz | Freischalten | Wert-Faktor | Startchance (Gew./Selten/Episch/Leg./Myth.) |
| --- | --- | --- | --- |
| Teich | frei | ×1 | 70 / 24 / 5 / 0,9 / 0,1 % |
| Fluss | 150 Coins | ×2,2 | 55 / 31 / 11 / 2,4 / 0,6 % |
| Ozean | 1.500 Coins | ×5 | 40 / 33 / 18 / 6,5 / 2,5 % |
| Tiefsee | 15.000 Coins | ×11 | 25 / 32 / 25 / 12 / 6 % |

Jeder Angelplatz hat 5 eigene Fische, einen je Seltenheit – alle mit eigenem Namen, eigenen
Farben und eigenem 3D-Modell (Körper, Flossen, Augen; seltene Fische leuchten):

- **Teich:** Goldfisch, Karpfen, Seerosen-Koi, Regenbogenforelle, Gold-Karpfen
- **Fluss:** Bachforelle, Hecht, Stör, Riesenwels, Flussdrache
- **Ozean:** Makrele, Lachs, Thunfisch, Schwertfisch, Riesenkrake
- **Tiefsee:** Laternenfisch, Vampirtintenfisch, Riesenkalmar, Tiefsee-Angler, Uralter Leviathan

### Upgrades (je 10 Stufen, Preise steigen)

| Upgrade | Wirkung pro Stufe | Startkosten | Faktor |
| --- | --- | --- | --- |
| Bessere Angel | Bisszeit −0,19 s (3,2 s → 1,3 s), +4 % Glück | 55 Coins | ×1,6 |
| Größere Tasche | +4 Plätze (8 → 48) | 45 Coins | ×1,55 |
| Glückshaken | +12 % Glück pro Stufe | 70 Coins | ×1,6 |

Der Glücksbonus (Angel + Glückshaken, zusammen bis 1,6) verstärkt die seltenen
Seltenheiten: Gewöhnlich bleibt ×1, Selten ×(1+Bonus), Episch ×(1+Bonus)² usw. Danach
wird neu normalisiert. Beispiel Teich mit Bonus 1,6: Mythisch steigt von 0,1 % auf 2,4 %.

## Steuerung

- Laufen: `W A S D` / Pfeiltasten / Stick
- Angel auswerfen: am Stegende **E** am Proximity-Prompt
- Fisch fangen: im „BISS!“-Fenster **JETZT KLICKEN!** antippen oder **E / Leertaste**
- Verkaufen: am goldenen Fisch-Stand **E**
- Shop: Knopf unten links, **B** oder am Shop-Stand **E**
- Schließen: **X** im Shop oder nochmal **B**

## Was liegt wo

```
src/
  ReplicatedStorage/GameConfig.luau                     -> ModuleScript "GameConfig"
  ServerScriptService/WorldBuilder.luau                 -> ModuleScript "WorldBuilder"
  ServerScriptService/GameServer.server.luau            -> Script "GameServer"
  StarterPlayer/StarterPlayerScripts/GameClient.client.luau -> LocalScript "GameClient"
build/build_rbxlx.py                                    -> baut dist/AngelSimulator.rbxlx aus src/
dist/AngelSimulator.rbxlx                               -> Build-Ergebnis (in .gitignore)
```

- **GameConfig** (ModuleScript): gemeinsame Daten für Server und Client – Seltenheiten,
  20 Fische (Name, Farben, Größe, Wert), 4 Angelplätze (Freischaltkosten, Wert-Faktor,
  Startgewichte), 3 Upgrades, Formeln (Kosten, Kapazität, Bisszeit, Glücksbonus,
  Seltenheits-Chancen, `rollRarity`) und Zahlenformat mit Tausenderpunkt.
- **WorldBuilder** (ModuleScript): baut die komplette Welt zur Laufzeit mit `Instance.new`:
  Hub mit Spawn, Bäumen und Blumen; goldener Verkaufsstand; Shop-Stand mit Dach; vier
  Angelplätze (Boden, Wasser, Steinkante, Weg, Steg mit Pfosten, gesperrtes Tor mit
  ProximityPrompt, Schild mit `SurfaceGui`, Angel-Prompt, Deko: Seerosen, Flusssteine,
  Korallen, leuchtende Kristalle, Palmen); unsichtbare Grenzwände; Wolken; Licht.
  Außerdem: 3D-Fischmodell für die Fang-Animation, Pose mit Schnur (`Beam`), Spritzer
  und Freischalt-Feuerwerk. `WorldBuilder.build()` gibt die Referenzen an GameServer zurück.
- **GameServer** (Script): Remotes (`Events`, `Actions`), Leaderstats `Coins` und `Fänge`,
  Angel-Ablauf (auswerfen → warten → Biss-Fenster → fangen/entwischen, mit Token gegen
  alte Timer), Tasche, Verkauf, Upgrades, Freischalten, DataStore `FishingSimulator_v1`
  (Schlüssel `Player_<UserId>`) mit Fallback und Autosave, `BindToClose`.
- **GameClient** (LocalScript): GUI im Glas-Look (dunkle halbtransparente Panels, runde
  Ecken, feine Leuchtränder): Coins/Tasche/Fänge-Panel mit Fortschrittsbalken, Legende der
  Seltenheiten, Shop-Panel (Upgrades + Angelplätze), Angel-Status, Reaktions-Minigame mit
  schrumpfendem Balken, Fang-/Verkaufs-Karte in Seltenheitsfarbe (Warteschlange), Toasts
  für Hinweise und Fehler, Soundeffekte über eingebaute `rbxasset://sounds/...`.
- **build/build_rbxlx.py**: erzeugt die `.rbxlx` (Roblox XML Version 4) mit allen Services
  und den Skripten, prüft XML, Services, Skripte und dass keine Geheimnisse enthalten sind.
  Die Datei beginnt direkt mit `<roblox ...>` und endet exakt mit `</roblox>` – der
  Upload-Parser der Asset-API lehnt sonst mit „Place Content Corrupted“ ab.

## Bauen und prüfen

Voraussetzungen: Python 3.9 oder neuer, keine weiteren Pakete.

```bash
python3 build/build_rbxlx.py            # erzeugt dist/AngelSimulator.rbxlx
stylua src                              # Formatierung (falls installiert)
luau-compile src/ReplicatedStorage/GameConfig.luau > /dev/null
luau-compile src/ServerScriptService/WorldBuilder.luau > /dev/null
luau-compile src/ServerScriptService/GameServer.server.luau > /dev/null
luau-compile src/StarterPlayer/StarterPlayerScripts/GameClient.client.luau > /dev/null
```

## Speichern

Gespeichert werden Coins, Upgrade-Stufen, freigeschaltete Angelplätze, die Fische in der
Tasche, `totalCaught` und `totalSold` im DataStore `FishingSimulator_v1` unter
`Player_<UserId>`. Gespeichert wird beim Verlassen, alle 120 Sekunden und beim
Herunterfahren (`BindToClose`). Klappt DataStore nicht, läuft das Spiel mit Sitzungsdaten
weiter; die GUI zeigt dann „Speichern nicht verfügbar – Fortschritt gilt nur für diese
Sitzung“.

## Veröffentlichen

Der API-Key wird **nie** ins Repo geschrieben, sondern nur als HTTP-Header `x-api-key`
benutzt (`$ROBLOX_API_KEY`).

```bash
# 1) Neue Experience anlegen (Scope universe:write) – liefert universeId und rootPlaceId
curl -X POST "https://apis.roblox.com/universes/v1/universes/create" \
  -H "x-api-key: $ROBLOX_API_KEY" -H "Content-Type: application/json" \
  -d '{"templatePlaceId": 95206881, "isPublish": false}'

# 2) Place veröffentlichen (Scope universe:publish, multipart)
curl -X PATCH "https://apis.roblox.com/assets/v1/assets/<placeId>" \
  -H "x-api-key: $ROBLOX_API_KEY" \
  -F 'request={"assetId":<placeId>,"assetType":"Place","published":true};type=application/json' \
  -F "fileContent=@dist/AngelSimulator.rbxlx;type=application/octet-stream"
# -> {"operationId": "..."}  danach:
curl -H "x-api-key: $ROBLOX_API_KEY" "https://apis.roblox.com/assets/v1/operations/<operationId>"
# -> "done": true, "response": { "revisionId": "...", "revisionCreateTime": "..." }
```

### Veröffentlichungsstand

| Schritt | Ergebnis |
| --- | --- |
| Neues GitHub-Repo | https://github.com/toroaas/angel-simulator |
| Experience anlegen | ausstehend (API-Key `konten/roblox.md` lag nicht im Arbeitsordner) |
| Place veröffentlichen | ausstehend |

Was Tobi im Browser machen muss, sobald die Experience angelegt ist (Creator Hub,
https://create.roblox.com/dashboard/creations):

1. Name auf **Angel-Simulator: Fang die Fische** setzen (EN: *Fishing Simulator: Catch the Fish*).
2. Beschreibung einfügen (Vorschlag):
   > Wirf deine Angel aus, warte auf den Biss und klick im richtigen Moment!
   > • Fange 20 verschiedene Fische in 5 Seltenheiten: Gewöhnlich bis Mythisch.
   > • Verkaufe deine Fische am goldenen Stand für Coins.
   > • Kauf dir eine bessere Angel, eine größere Tasche und den Glückshaken.
   > • Schalte Fluss, Ozean und Tiefsee frei – dort warten die richtig dicken Fische!
   > • Dein Fortschritt wird automatisch gespeichert.
   >
   > Viel Spaß beim Angeln!
3. Unter **Settings → Permissions / Visibility** auf **Public** stellen (ggf. Alters-Fragebogen).
4. Kurz selbst im Client starten und prüfen, ob alles wie gedacht aussieht.

## Sicherheit

- Kein API-Key, kein Token und keine `roblox.md` im Repo (`.gitignore` schützt zusätzlich).
- Das Build-Skript bricht ab, wenn die Place-Datei `x-api-key`, `roblox_key` oder eine lange
token-artige Zeichenkette enthält.

## Bekannte Grenzen

- Gebaut ohne Roblox Studio und ohne Roblox-Laufzeit. Geprüft: Luau-Syntax (`luau-compile`),
  Lint (`luau-analyze`), Formatierung (`stylua`), Rechenlogik in `GameConfig`
  (Standalone-Luau-Tests: 20 Fische, Kosten, Kapazität, Bisszeit, Chancen, Verteilung per
  Monte-Carlo, Erwartungswerte, Zahlenformat) und die Annahme der Place-Datei durch die
  Roblox-Publish-Pipeline. Ein echter Probelauf im Roblox-Client war hier nicht möglich.
- Soundeffekte nutzen eingebaute Roblox-Sounds (`rbxasset://sounds/...`). Falls ein Sound
  auf einem Gerät fehlt, bleibt er stumm – das Spiel läuft weiter.
- Die Angel selbst ist nur als Pose + Schnur dargestellt (kein Werkzeug in der Hand).
