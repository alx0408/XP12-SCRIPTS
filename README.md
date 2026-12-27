# XP12-SCRIPTS

This is the compilation of my Lua files that I use with X-Plane 12, plus the script I use to back up my X-Plane settings.

Development happens on macOS, X-Plane itself runs on Windows.

## Folder overview

| Folder | Contents |
|---|---|
| [LUA-SCRIPTS/](LUA-SCRIPTS/) | [FlyWithLua NG+](https://forums.x-plane.org/index.php?/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-12-win-lin-mac/) scripts for X-Plane 12: aircraft command mappings, hardware helpers, flight analysis and the failure/incident system. Also holds the config and documentation files that belong to them, and DataRef/command reference lists. |
| [XP-BACKUP/](XP-BACKUP/) | PowerShell backup tool for Windows. Copies selected X-Plane 12 files (preferences, logbooks, FlyWithLua scripts, aircraft settings, ...) to OneDrive and keeps several dated versions. |

The scripts in `LUA-SCRIPTS/` are meant to be copied into `X-Plane 12/Resources/plugins/FlyWithLua/Scripts`. The backup tool in turn saves exactly that folder again.

---

## LUA-SCRIPTS

### Scripts

- **AC Commands 2.2.lua** – Aircraft-independent command layer: creates `FlyWithLua/AircraftCommands/...` commands (Replay OFF and unpause, Reverser 1/2, Feather 1/2 (B58), NavMapper, HeadingMapper (C172), XPDR OFF/STBY/ON/ALT/IDENT for a rotary switch (PA-18 and Stinson L-5: turns the cockpit knob stepwise), Fuel Sel UP/DOWN/OFF (C172, PA-18, Stinson L-5), AirCon toggle, SR22 Temp up/down, SR22 Alternate Air toggle, Ice Light ON/OFF (B58, SR22), Pilot/Copilot Flood Light ON/OFF (C172, SR22), SR22, B58 and C172 Dimmer up/down for a rotary switch (the C172 flood light and dimmer commands also work in the PA-18 and Stinson L-5): panel flood light (C172: glareshield), or instrument brightness while the select button is held) so the same joystick/keyboard buttons do the right thing in different aircraft. Also provides long-press commands (`.../LP ...`): short press fires command A on release, holding 1 s fires command B (e.g. Generator ON / OFF, TKS OFF / ON). Aircraft-specific commands are only active in their aircraft (ICAO check).
- **FlightSchoolLogger V1.4.lua** – Telemetry logger for training flights. Start/stop via the toggle command `FlyWithLua/Flightschool/ToggleTelemetryLogger`; writes airspeed, vertical speed, attitude, G-load, control inputs, gear/flaps, wind, engine data etc. to a timestamped text file in `X-Plane 12/Output/`.
- **Honeycomb Bravo LED Control V2.lua** – Drives the LEDs of the Honeycomb Bravo Throttle Quadrant via HID: autopilot mode lights, gear lights and the annunciator panel. Detects the loaded aircraft and applies per-aircraft settings (e.g. GA profile for C172/SR22). Includes a command to force an LED refresh.
- **LandingRate 4.2.lua** – Landing-rate monitor: measures vertical speed and G-force at touchdown, shows an on-screen popup and appends the result to `LandingRate.log`. Has a debug macro in the FlyWithLua menu.
- **LandingReplay 1.2.lua** – One command (`FlyWithLua/LandingReplay`) enters replay mode, switches to chase view, rewinds quickly and pauses at a target height (50 ft AGL) so a landing can be reviewed. Replay is left again with `FlyWithLua/Replay_OFF_and_Unpause` (provided by AC Commands).
- **rotAIR Enhancers 2.1.lua** – Encoder acceleration for the rotAIR panel: slow turning gives 1° steps, fast turning is detected and gives bigger steps. Covers heading, OBS1, compass/DG sync (C172), OBS2 and ADF card (`FlyWithLua/rotAIR/...`).
- **Smoothen View 2.3.lua** – Smooth camera control for a 4-direction hat switch: maps up/down/left/right to QuickLook views and detects quick direction combinations as diagonals (with a short input freeze). Commands `FlyWithLua/smoothview/hat_2` (down), `hat_4` (left), `hat_6` (right), `hat_8` (up).
- **ToLissA320-Enhancer 3.2.lua** – Collection of custom commands for the ToLiss A320neo (`FlyWithLua/ToLiss/...`) that the aircraft does not offer natively or that need better behaviour: wipers, anti-ice and probe heat, ND mode selection, enhanced BARO and ALT increments, anti-skid/NWS, ET clock, multi-step pitch trim, rudder trim, reverse hold, weather radar controls, cockpit door, transponder and TCAS settings. Only loads in the ToLiss A320neo (ICAO `A20N`).
- **xp12_incidents_v4_0.lua** – Custom failure and incident system for the Laminar standard aircraft (C172, SR22, B58 (REP)): random failures based on MTBF with realistic preconditions, fuel cap/leak, doors, overvoltage cascade, smoke, random engine failure and more. V4.0 adds a control panel window (FLW macro "xp12 Incidents V4.0: Control Panel") to switch failures ON/OFF per profile and to trigger/reset them manually; failures, recharge battery and the preflight guards are operated via the panel only (no per-failure commands, because FlyWithLua allows max. 250 commands for all scripts together). Configuration in `xp12_incidents_config.txt`, details in `xp12_incidents_readme.txt`.

### Supporting files

- **xp12_incidents_config.txt** – Configuration for the incident system (script mode, default MTBF, engine failure settings, per-failure values).
- **xp12_incidents_readme.txt** – Full reference documentation for the incident system.
- **DataRefs.txt** – Reference list of X-Plane DataRefs.
- **DataRefs - failures only.txt** – Reduced DataRef list with only the failure DataRefs used by the incident system.
- **Commands.txt** – Reference list of X-Plane commands.

---

## XP-BACKUP

Backs up selected X-Plane 12 files to a `XP12-BACKUP` folder in OneDrive. What is saved is defined only in the config file, nothing needs to be changed in the scripts.

- **XP12-Backup.ps1** – The actual backup script. Reads the config, creates a new dated copy per run (`[SICHERN]`), keeps a single incrementally updated mirror for large, rarely changing folders (`[SPIEGELN]`, never deletes anything) and removes old backups beyond the configured number. `-Probelauf` only shows what would happen.
- **XP12-Backup-Config.txt** – Configuration: X-Plane and backup paths (Windows and Mac), number of backups to keep, and the lists of files/folders to save or mirror (with optional file filters).
- **XP12-Backup-Start.ps1** – Starter with a small menu: backup only, backup and shut down Windows, dry run, or cancel. This is what the taskbar icon launches.
- **XP12-Backup.cmd** – Double-click launcher for the starter menu (handles the PowerShell execution policy).
- **XP12-Backup-Einrichten.cmd** – One-time setup: double-click to create the "XP12 Backup" desktop shortcut.
- **XP12-Backup-Verknuepfung-erstellen.ps1** – Creates that shortcut (pinnable to the taskbar). Not started directly, only via the setup `.cmd`.
