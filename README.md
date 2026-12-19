# Echo Courier — Complete Portfolio & CV Documentation (RO / EN / DE)

**Repository:** [https://github.com/rian-niculet/Echo-Courier](https://github.com/rian-niculet/Echo-Courier)  
**Engine:** Godot 4.5 (GL Compatibility Renderer, Typed GDScript)  
**Target Platform:** Android (Google Play `.aab` ready) & Desktop (Portrait & Landscape)  
**Project Metrics:** `35` GDScript files (`9,728` LOC) · `19` `.tscn` scenes · `43` CC0 3D `.glb` models · `2` OFL fonts (`Fredoka`, `Lilita One`) · `15/15` automated Godot 4.5 headless runtime checks passing

> [!TIP]
> Acest document este structurat pentru **CV, LinkedIn, interviuri tehnice și README GitHub**. Conține exact aceleași informații tehnice și de design în **Română**, **English** și **Deutsch**.

---

# 1. Architecture Overview (Shared Reference)

```mermaid
flowchart TD
    Main["game/main.gd (Orchestrator)"] --> Street["EndlessStreet3D (Chunks, Weather, Districts)"]
    Main --> Player["Player3D (Bike, Stunts, Cutscene, Headlight)"]
    Main --> Echoes["EchoGhost3D / EchoGlitch3D / Boss Rival"]
    Main --> Objects["Traffic, Pickup/Dropoff, PowerUps, Ramps, SpeedPads, Cones"]
    Main --> HUD["HUD (Mini-Radar, Safe Area, Police Strobe, Swipe, Pause)"]
    Main --> Menus["StartMenu, MetaShopUI, SupplyCrate, GameOverPopup, SettingsUI, ConsentPopup"]
    Main --> Save["SaveManager (Autoload, SHA-256 Integrity)"]
    Main --> Ads["AdManager (Autoload, Mock + AdMob/UMP Hooks)"]
    Main --> IAP["IAPManager (Autoload, Mock + Play Billing Hooks)"]
    Main --> GPGS["PlayGamesManager (Mock Leaderboard & Cloud Save)"]
    Main --> Audio["SfxSynth & MusicSynth (Procedural 116 BPM)"]
```

| Folder | Key Files | Responsibility |
| :--- | :--- | :--- |
| `core/` | `save_manager.gd`, `ad_manager.gd`, `iap_manager.gd`, `play_games_manager.gd`, `game_config.gd`, `skin_catalog.gd`, `skin_data.gd`, `echo_recording.gd`, `model_library.gd`, `music_synth.gd`, `sfx_synth.gd`, `ui_theme.gd` | Reusable mobile foundation: signed persistence, monetization/privacy hooks, config, catalog, procedural audio, 3D model loader, UI design system. |
| `game/arena/` | `endless_street_3d.gd`, `endless_street_3d.tscn` | Infinite streaming street chunks, 3 districts (`Suburbs` → `Downtown` → `Metro Express`), day/night cycle, rain splashes, atmosphere lock, pedestrians. |
| `game/player/` | `player_3d.gd`, `player_3d.tscn` | Articulated cyclist (Boy/Girl), progressive auto-speed, dash, air stunts & `SUPER FLIP!`, 3-stage intro cutscene, automatic night headlight. |
| `game/echo/` | `echo_ghost_3d.gd`, `echo_glitch_3d.gd` | Recorded trajectory replay with original skin, coast/cruise pacing, dash wakes, power-up stealing, Golden Boss Rival every 5 deliveries. |
| `game/objects/` | `pickup_zone_3d`, `dropoff_zone_3d`, `traffic_car_3d`, `power_up_3d`, `coin_orb_3d`, `stunt_ramp_3d`, `speed_pad_3d`, `cone_cluster_3d` | Gameplay interactions, traffic lanes, VIP 2X orders, collectible coin lines, sidewalk shortcuts, obstacles & boost pads. |
| `game/ui/` | `hud.gd`, `start_menu.gd`, `meta_shop_ui.gd`, `supply_crate_overlay.gd`, `game_over_popup.gd`, `settings_ui.gd`, `consent_popup.gd`, `animated_bike_banner.gd`, `floating_text_3d.gd` | Responsive Portrait/Landscape UI, Mini-Radar strip, Safe Area padding, Police strobe, CS:GO-style Supply Crate roulette, live 3D menu banner. |
| `assets/` | `models/` (43 `.glb`), `sprites/` (CC0 icons), `fonts/` (OFL), `LICENSES_THIRD_PARTY.md` | Licensed third-party 3D/2D/font assets with full attribution. |

---

# 2. 🇷🇴 Documentație în Română

## Prezentare scurtă (pentru CV / LinkedIn)
**Echo Courier** — *Joc arcade 3D endless-runner de livrări pe bicicletă, dezvoltat solo în Godot 4.5 (GDScript tipat), pregătit pentru Google Play.*  
Am proiectat o arhitectură modulară reutilizabilă (35 scripturi, 9.728 linii de cod, 19 scene, 43 modele 3D CC0) cu sistem unic de **Echo Ghosts** (reluări ale propriilor curse anterioare cu skin-ul original), ciclu dinamic zi/noapte/vreme, audio procedural (sintetizator muzică 116 BPM + SFX), salvare semnată **SHA-256**, hook-uri GDPR/UMP, AdMob, Google Play Billing și Play Games Services, plus teste automate headless în Godot 4.5 (`15/15 PASS`).

### Bullet points gata de pus în CV
- Dezvoltat **Echo Courier**, un joc mobil 3D în **Godot 4.5 (Typed GDScript)** cu arhitectură modulară (`core/` reutilizabil separat de `game/`) pregătit pentru export Android `.aab`.
- Implementat mecanica principală **Echo Ghost Replay** (`EchoRecording`, `EchoGhost3D`): înregistrarea și redarea curselor anterioare cu multiplicator de recompensă (`+0.20x`/Echo), `Golden Boss Rival` și fantome care pot fura power-up-uri.
- Construit un sistem complet de UI responsiv Portrait/Landscape cu **HUD Mini-Radar**, **Safe Area** pentru telefoane cu notch, bordură stroboscopică la timp scăzut (`<= 6.0s`), control swipe invizibil și cutscene 3D în 3 etape.
- Integrat **SaveManager** cu verificare de integritate **SHA-256**, **AdManager** (Rewarded Revive, 2x Coins, Supply Crate, Interstitials cu frequency cap), **IAPManager** și **GDPR/UMP Consent** în mod mock decuplat pentru testare rapidă pe desktop.
- Creat un pipeline de verificare automată **Godot 4.5 headless** (`15/15` aserțiuni trecute pe gameplay, economie, HUD și persistență).

## Loop de Gameplay & Mecanici
- **Pornire & Control:** Cutscene cinematic 3D în 3 faze (salut → urcare pe șa → wheelie launch), viteză progresivă automată, direcționare fluidă prin **swipe orizontal** pe mobil sau **A/D / Săgeți** pe PC + buton **TURBO/DASH** (`Space`).
- **Livrări & Scor:** Ridici pachete din zonele Cyan **Pickup** și le livrezi la casele Gold **Dropoff** pentru timp bonus, coins și streak multiplier. Comenzile **HOT VIP 2X** dublează recompensele și, la `x5` streak sau `2` VIP-uri consecutive, activează **SUNSET RUSH (Fever Mode)**.
- **Echo Ghosts & Risc-Recompensă:** Curse anterioare reapar ca fantome cu skin-ul folosit atunci (până la 5 active, cu multiplicator `+0.20x` per Echo). **Close Call** acordă bonusuri; trecerea ultra-apropiată (`< 1.85m`) declanșează **INSANE GRAZE!** cu slow-mo (`0.14s` la `0.42x`), `+100` scor și `+2` coins.
- **Lume Vie & Varietate:** Trafic pe 4 benzi (sens și contrasens), 3 districte (`Suburbs`, `Downtown Core`, `Metro Express`), rampe **Air Stunt** (+ **`SUPER FLIP!`** la Dash în aer), **Speed Pads**, jaloane de șantier, **Green Wave** (curățarea benzii), scurtături pe trotuar cu arce de monede, **Golden Boss Rival** la fiecare 5 livrări.
- **Ciclu Zi/Noapte, Vreme & Atmosphere Lock:** Tranzit dinamic zi/apus/noapte/ploaie cu **far conic automat** noaptea (`SpotLight3D` + fascicul volumetric) și stropi de ploaie pe asfalt; opțiune de blocare în Setări (`AUTO` / `DAY` / `SUNSET` / `NIGHT` / `RAIN`).
- **Moduri Challenge:** `Standard Run`, `Echo Storm`, `One-Hit Blitz`, `No-Dash Rush`.

## Meta-Progresie, Personalizare & Audio
- **8 Upgrade-uri Permanente:** Dash Cooldown, Bonus Delivery Time, Magnet Radius, Near-Miss Reward, Top Speed, Power-Up Duration, Combo Window, VIP Bonus.
- **3 Gadget-uri Echipabile:** `Shield`, `Mini Magnet`, `Sonic Horn`.
- **Personalizare:** Personaje jucabile (`Boy` / `Girl`), 8 vopsele de bicicletă, 7 trail-uri (inclusiv `Rainbow Prism`), căști 3D (`Aero Racer`, `Cyber Visor`, `Gold Crown`, `Twin Fin`, `Halo Ring`).
- **Supply Crate:** Animație stil ruletă CS:GO (`1` gratuită/zi + extra via Rewarded Ad).
- **Retenție:** `Courier Ranks` (1–6), `Daily Contracts`, `Login Streak`, `6 Achievements`, statistici de carieră, **milestone `10+` livrări (`+60` coins)**, **Rate Prompt** prietenos.
- **Audio Procedural:** `MusicSynth` (loop Sunset-Synthwave 116 BPM generat din cod, cu intensitate dinamică) + `SfxSynth` (claxon/sonerie de bicicletă, livrări, coin, UI, ruletă, stunt jump, game over).

## Monetizare, Conformitate & Pregătire Google Play
- **Securitate:** `SaveManager` semnează JSON-ul cu **SHA-256** și revine automat la valori sigure dacă fișierul e corupt/modificat.
- **Privacy / GDPR:** Fereastră stil Google UMP (`ConsentPopup`) + buton **Privacy Settings** în meniu.
- **Monetizare non-intruzivă:** `AdManager` și `IAPManager` rulează în `mock_mode` pe desktop, pregătite pentru Google AdMob & Google Play Billing (`remove_forced_ads`, `starter_pack`, `coin_pack_small`, Revive, 2x Coins, Supply Crate). Zero reclame în timpul cursei.
- **Google Play Games:** `PlayGamesManager` cu hook-uri mock pentru Leaderboard & Cloud Save + preset Android `.aab` (`export_presets.cfg`) și [PUBLISHING_CHECKLIST.md](file:///C:/Users/User/.gemini/antigravity/scratch/echo_courier/PUBLISHING_CHECKLIST.md).

## Rulare & Testare Locală
```powershell
# Pornire în editor: deschide project.godot în Godot 4.5 și apasă F5
# Verificare rapidă headless CLI:
Godot_v4.5-stable_win64_console.exe --headless --path . --quit-after 3
```

---

# 3. 🇬🇧 English Documentation

## Short Summary (CV / LinkedIn)
**Echo Courier** — *3D endless bicycle courier arcade game built solo in Godot 4.5 (Typed GDScript), architected for Google Play.*  
Engineered a modular, reusable mobile game foundation (`35` GDScript files, `9,728` LOC, `19` scenes, `43` CC0 3D models) featuring a signature **Echo Ghost Replay** loop, dynamic day/night/weather system with automatic headlights, procedural audio (`116 BPM` synth music + SFX), **SHA-256** tamper-resistant saves, decoupled **AdMob / IAP / GDPR / Play Games** hooks, and an automated Godot 4.5 headless smoke test (`15/15 PASS`).

### Resume Bullet Points
- Architected and built **Echo Courier**, a 3D mobile arcade game in **Godot 4.5 (Typed GDScript)** with a decoupled reusable `core/` template ready for future Android `.aab` titles.
- Designed the **Echo Ghost Replay** mechanic (`EchoRecording`, `EchoGhost3D`): records past player runs with original skins, scales rewards (`+0.20x`/Echo), introduces power-up-stealing ghosts, and spawns a **Golden Boss Rival** every 5 deliveries.
- Built a responsive Portrait/Landscape UI featuring a live **HUD Mini-Radar**, mobile **Safe Area** notch handling, low-time police strobe alert (`<= 6.0s`), invisible swipe steering, and a 3-stage 3D intro cutscene.
- Implemented **SHA-256 signed persistence** (`SaveManager`), **GDPR/UMP consent flow**, frequency-capped **AdManager** (Revive, 2x Coins, Supply Crate), **IAPManager**, and **PlayGamesManager** with desktop mock modes.
- Verified core gameplay, economy milestones, HUD layout, and persistence via an automated **Godot 4.5 headless** test suite (`15/15` passing assertions).

## Core Gameplay & Mechanics
- **Controls & Onboarding:** 3-stage 3D intro cutscene (wave → vault onto saddle → wheelie launch), progressive auto-acceleration, clean horizontal **swipe steering** on mobile (`A/D` or Arrows on desktop), and **TURBO/DASH** (`Space`).
- **Delivery Loop:** Collect Cyan **Pickup** parcels and deliver to Gold **Dropoff** houses for bonus time, coins, and combo streaks. **HOT VIP 2X** orders double payouts; reaching a `x5` streak or `2` consecutive VIPs triggers **SUNSET RUSH (Fever Mode)**.
- **Echo Ghosts & Risk-Reward:** Past runs replay as ghosts wearing their recorded skins (up to 5 active, `+0.20x` reward multiplier each). **Close Calls** grant bonus score/coins; ultra-close passes (`< 1.85m`) trigger **INSANE GRAZE!** slow-mo (`0.14s` at `0.42x`), `+100` score, and `+2` coins.
- **Living City & Variety:** 4-lane bidirectional traffic, 3 districts (`Suburbs`, `Downtown Core`, `Metro Express`), **Air Stunt Ramps** (+ airborne **`SUPER FLIP!`**), **Speed Pads**, construction cone clusters, **Green Wave** lane clears, sidewalk coin shortcuts, and a **Golden Boss Rival** every 5 deliveries.
- **Atmosphere & Weather:** Dynamic day/sunset/night/rain cycle with an **automatic night headlight** (`SpotLight3D` + volumetric cone) and rain splashes, plus **Atmosphere Lock** in Settings (`AUTO` / `DAY` / `SUNSET` / `NIGHT` / `RAIN`).
- **Challenge Modes:** `Standard Run`, `Echo Storm`, `One-Hit Blitz`, `No-Dash Rush`.

## Meta-Progression, Customization & Audio
- **8 Permanent Upgrades:** Dash Cooldown, Bonus Delivery Time, Magnet Radius, Near-Miss Reward, Top Speed, Power-Up Duration, Combo Window, VIP Bonus.
- **3 Equippable Gadgets:** `Shield`, `Mini Magnet`, `Sonic Horn`.
- **Cosmetics:** Playable riders (`Boy` / `Girl`), 8 bike paints, 7 trails (including animated `Rainbow Prism`), and 3D helmets (`Aero Racer`, `Cyber Visor`, `Gold Crown`, `Twin Fin`, `Halo Ring`).
- **Supply Crate:** CS:GO-style roulette animation (`1` free daily crate + rewarded ad rolls).
- **Retention:** `Courier Ranks` (1–6), `Daily Contracts`, `Login Streak`, `6 Achievements`, career stats, **`10+` deliveries milestone (`+60` coins)**, and a friendly rate prompt.
- **Procedural Audio:** `MusicSynth` (`116 BPM` Sunset-Synthwave loop with dynamic intensity) and `SfxSynth` (bike bell near echoes, pickups, deliveries, coins, stunts, UI, roulette, game over).

## Monetization, Privacy & Google Play Readiness
- **Save Security:** SHA-256 signed JSON envelope with safe fallback on corruption or tampering.
- **Privacy Compliance:** Google-style UMP consent dialog (`ConsentPopup`) + accessible **Privacy Settings**.
- **Player-Friendly Monetization:** Mock-ready `AdManager` & `IAPManager` (`remove_forced_ads`, `starter_pack`, `coin_pack_small`, Revive, 2x Coins, Supply Crate); zero mid-run interstitials.
- **Google Play Integration:** `PlayGamesManager` mock hooks for Leaderboards & Cloud Save, Android `.aab` preset (`export_presets.cfg`), and [PUBLISHING_CHECKLIST.md](file:///C:/Users/User/.gemini/antigravity/scratch/echo_courier/PUBLISHING_CHECKLIST.md).

---

# 4. 🇩🇪 Deutsche Dokumentation

## Kurzprofil (Lebenslauf / LinkedIn)
**Echo Courier** — *3D-Endless-Runner-Arcade-Spiel rund um einen Fahrradkurier, eigenständig in Godot 4.5 (typisiertes GDScript) für Google Play entwickelt.*  
Modulare, wiederverwendbare Mobile-Architektur (`35` GDScript-Dateien, `9.728` Codezeilen, `19` Szenen, `43` CC0-3D-Modelle) mit **Echo-Ghost-Replay-Mechanik**, dynamischem Tag/Nacht/Wetter-System inkl. automatischem Fahrradlicht, prozeduralem Audio (`116 BPM` Synth-Loop + SFX), **SHA-256-signierter Speicherung**, entkoppelten **AdMob-/IAP-/DSGVO-/Play-Games-Hooks** sowie automatisiertem Godot-4.5-Headless-Test (`15/15 PASS`).

### Stichpunkte für den Lebenslauf
- Konzeption und Entwicklung von **Echo Courier** in **Godot 4.5 (Typed GDScript)** mit wiederverwendbarem `core/`-Template und Android-`.aab`-Exportkonfiguration.
- Implementierung der **Echo-Ghost-Replay-Mechanik** (`EchoRecording`, `EchoGhost3D`): Aufzeichnung früherer Läufe inkl. Skin, Belohnungsmultiplikator (`+0,20x`/Echo), Power-up-stehlenden Geistern und **Golden Boss Rival** alle 5 Lieferungen.
- Erstellung eines responsiven Portrait/Landscape-UIs mit **HUD Mini-Radar**, **Safe-Area**-Unterstützung für Notch-Displays, rot/blauem Stroboskop-Rahmen bei Zeitnot (`<= 6,0s`), unsichtbarer Wischsteuerung und 3-stufiger 3D-Intro-Cutscene.
- Aufbau von **SHA-256-signierter Persistenz** (`SaveManager`), **DSGVO/UMP-Consent-Flow**, frequenzbegrenztem **AdManager** (Revive, 2x Coins, Supply Crate), **IAPManager** und **PlayGamesManager** mit Desktop-Mock-Modus.
- Absicherung von Gameplay, Wirtschaftslogik, HUD-Layout und Speicherung durch einen automatisierten **Godot-4.5-Headless-Test** (`15/15` bestandene Assertions).

## Kern-Gameplay & Mechaniken
- **Steuerung & Einstieg:** 3-stufige 3D-Intro-Cutscene (Winken → Aufsteigen → Wheelie-Start), progressive Auto-Geschwindigkeit, flüssige horizontale **Wischsteuerung** mobil (`A/D` bzw. Pfeiltasten am PC) und **TURBO/DASH** (`Space`).
- **Lieferloop:** Cyan-Pakete (**Pickup**) aufnehmen und an goldene **Dropoff**-Häuser liefern für Bonuszeit, Coins und Combo-Multiplikator. **HOT VIP 2X**-Aufträge verdoppeln Belohnungen; ab `x5`-Streak oder `2` VIP-Lieferungen in Folge startet **SUNSET RUSH (Fever Mode)**.
- **Echo Ghosts & Risiko-Belohnung:** Vergangene Läufe fahren als Geister im damaligen Skin mit (bis zu 5 aktiv, je `+0,20x`-Multiplikator). **Close Calls** geben Boni; extrem knappe Überholmanöver (`< 1,85m`) aktivieren **INSANE GRAZE!** mit Slow-Mo (`0,14s` bei `0,42x`), `+100` Punkten und `+2` Coins.
- **Lebendige Stadt & Abwechslung:** 4-spuriger Verkehr in beide Richtungen, 3 Bezirke (`Suburbs`, `Downtown Core`, `Metro Express`), **Stunt-Rampen** (+ **`SUPER FLIP!`** bei Dash in der Luft), **Speed Pads**, Baustellen-Hütchen, **Green Wave**, Gehweg-Abkürzungen mit Münzbögen und **Golden Boss Rival** alle 5 Lieferungen.
- **Atmosphäre & Wetter:** Dynamischer Tag/Sonnenuntergang/Nacht/Regen-Zyklus mit **automatischem Nachtscheinwerfer** (`SpotLight3D` + Lichtkegel) und Regenspritzern sowie **Atmosphere Lock** in den Einstellungen (`AUTO` / `DAY` / `SUNSET` / `NIGHT` / `RAIN`).
- **Challenge-Modi:** `Standard Run`, `Echo Storm`, `One-Hit Blitz`, `No-Dash Rush`.

## Meta-Progression, Anpassung & Audio
- **8 permanente Upgrades:** Dash-Cooldown, Bonus-Lieferzeit, Magnetradius, Near-Miss-Bonus, Höchstgeschwindigkeit, Power-up-Dauer, Combo-Fenster, VIP-Bonus.
- **3 ausrüstbare Gadgets:** `Shield`, `Mini Magnet`, `Sonic Horn`.
- **Kosmetik:** Spielbare Fahrer (`Boy` / `Girl`), 8 Fahrradfarben, 7 Trails (inkl. animiertem `Rainbow Prism`), 3D-Helme (`Aero Racer`, `Cyber Visor`, `Gold Crown`, `Twin Fin`, `Halo Ring`).
- **Supply Crate:** Roulette-Animation im CS:GO-Stil (`1` gratis pro Tag + optionale Rewarded-Ad-Rolls).
- **Retention:** `Courier Ranks` (1–6), `Daily Contracts`, `Login Streak`, `6 Achievements`, Karrierestatistiken, **`10+`-Lieferungen-Meilenstein (`+60` Coins)** und freundlicher Bewertungsdialog.
- **Prozedurales Audio:** `MusicSynth` (`116 BPM` Sunset-Synthwave-Loop mit dynamischer Intensität) & `SfxSynth` (Fahrradklingel in Echo-Nähe, Lieferungen, Coins, Stunts, UI, Roulette, Game Over).

## Monetarisierung, Datenschutz & Google-Play-Vorbereitung
- **Speichersicherheit:** SHA-256-signierter JSON-Umschlag mit sicherem Fallback bei Manipulation oder Beschädigung.
- **Datenschutz:** Google-konformer UMP-Einwilligungsdialog (`ConsentPopup`) + jederzeit erreichbare **Privacy Settings**.
- **Spielerfreundliche Monetarisierung:** Mock-fähiger `AdManager` & `IAPManager` (`remove_forced_ads`, `starter_pack`, `coin_pack_small`, Revive, 2x Coins, Supply Crate); keine Werbeunterbrechungen während eines Laufs.
- **Google-Play-Integration:** `PlayGamesManager` (Mock-Hooks für Bestenliste & Cloud Save), Android-`.aab`-Preset (`export_presets.cfg`) und [PUBLISHING_CHECKLIST.md](file:///C:/Users/User/.gemini/antigravity/scratch/echo_courier/PUBLISHING_CHECKLIST.md).
