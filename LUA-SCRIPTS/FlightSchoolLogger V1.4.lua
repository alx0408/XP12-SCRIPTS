-- Flightschool Telemetry Logger
-- Output: X-Plane 12/Output/Flightschool_Log_YYYYMMDD_HHMMSS.txt
--
-- Zweck: Aufzeichnung der Flugdaten von Trainingsfluegen, ca. 1 Zeile pro Sekunde (do_often).
-- Bewusst NICHT Aufgabe dieses Scripts:
--   - Landung (Sinkrate, G beim Aufsetzen): wird mit LandingRate gemessen.
--     Die Landeauswertung (LANDING_SUMMARY) wurde am 30.12.2026 bewusst entfernt, weil sie
--     beim 1-s-Takt falsche Werte lieferte. Nicht wieder einbauen.
--   - Ruckler / FPS / CPU- und GPU-Zeiten: werden nicht erfasst.
-- Logs mit weniger als FS_MIN_AIR_TIME Sekunden Flugzeit in der Luft werden beim Beenden geloescht.

--------------------------------------------------
-- DATAREFS
--------------------------------------------------

dataref("FS_IAS", "sim/flightmodel/position/indicated_airspeed", "readonly")
dataref("FS_GS_MS", "sim/flightmodel/position/groundspeed", "readonly")
dataref("FS_VSI_FPM", "sim/cockpit2/gauges/indicators/vvi_fpm_pilot", "readonly")
dataref("FS_PITCH_DEG", "sim/flightmodel/position/theta", "readonly")
dataref("FS_BANK_DEG", "sim/flightmodel/position/phi", "readonly")
dataref("FS_HDG_TRUE", "sim/flightmodel/position/true_psi", "readonly")   -- nur zur Umrechnung der Windrichtung
dataref("FS_HDG_MAG", "sim/flightmodel/position/mag_psi", "readonly")
dataref("FS_AGL_M", "sim/flightmodel/position/y_agl", "readonly")
dataref("FS_ALT_MSL_M", "sim/flightmodel/position/elevation", "readonly")
dataref("FS_LAT", "sim/flightmodel/position/latitude", "readonly")
dataref("FS_LON", "sim/flightmodel/position/longitude", "readonly")

dataref("FS_FLAPS_RATIO", "sim/flightmodel2/controls/flap_handle_deploy_ratio", "readonly")
dataref("FS_GEAR_HANDLE", "sim/cockpit2/controls/gear_handle_down", "readonly")

dataref("FS_SLIP_DEG", "sim/cockpit2/gauges/indicators/slip_deg", "readonly")
dataref("FS_RUDDER_IN", "sim/joystick/yoke_heading_ratio", "readonly")
dataref("FS_ELEV_IN", "sim/joystick/yoke_pitch_ratio", "readonly")
dataref("FS_AIL_IN", "sim/joystick/yoke_roll_ratio", "readonly")

dataref("FS_G_NORMAL", "sim/flightmodel/forces/g_nrml", "readonly")
dataref("FS_Q_DEGS", "sim/flightmodel/position/Q", "readonly")
dataref("FS_ONGROUND_ANY", "sim/flightmodel/failures/onground_any", "readonly")
dataref("FS_SIM_PAUSED", "sim/time/paused", "readonly")
dataref("FS_ZULU_TIME_SEC", "sim/time/zulu_time_sec", "readonly")

-- Wind am Flugzeug: Staerke in m/s, Richtung rechtweisend (wird beim Schreiben umgerechnet)
dataref("FS_WIND_SPEED_MS", "sim/weather/aircraft/wind_now_speed_msc", "readonly")
dataref("FS_WIND_DIR_TRUE", "sim/weather/aircraft/wind_now_direction_degt", "readonly")

-- Bremspedale 0..1, Autopilot 0/1 (servos_on = Servos steuern wirklich;
-- autopilot_on stand in der SR22 dauerhaft auf 1)
dataref("FS_BRAKE_L", "sim/cockpit2/controls/left_brake_ratio", "readonly")
dataref("FS_BRAKE_R", "sim/cockpit2/controls/right_brake_ratio", "readonly")
dataref("FS_AP_ON", "sim/cockpit2/autopilot/servos_on", "readonly")

FS_RPM = dataref_table("sim/cockpit2/engine/indicators/prop_speed_rpm")
FS_MAP = dataref_table("sim/cockpit2/engine/indicators/MPR_in_hg")
FS_GEAR_DEPLOY = dataref_table("sim/flightmodel2/gear/deploy_ratio")
FS_GEAR_WOW = dataref_table("sim/flightmodel2/gear/on_ground")

-- Motor-, Leistungs- und Autopilot-Daten (nur Motor 1 = Index 0).
-- Nur die Referenz wird hier geholt, gelesen wird erst beim Schreiben einer Zeile.
-- { Typ, DataRef }: "f"/"d"/"i" = Einzelwert float/double/int, "vf"/"vi" = Array float/int
--
-- EINHEITEN: Temperaturen werden als Rohwerte geloggt. Die Aussentemperatur ist immer
-- Celsius. CHT_CYL, EGT, ITT und oil_temperature liefern je nach Flugzeug C ODER F,
-- trotz "deg_cel"/"deg_C" im Namen. SR22 REP: CHT_CYL und EGT in C, oil_temperature in F.
FS_ENG_REFS = {}
for key, def in pairs({
    cht_cyl   = { "vf", "sim/cockpit2/engine/indicators/CHT_CYL_deg_cel" },
    egt       = { "vf", "sim/cockpit2/engine/indicators/EGT_deg_cel" },
    itt       = { "vf", "sim/cockpit2/engine/indicators/ITT_deg_cel" },   -- nur Turbinentriebwerke, nicht die TIT
    fuel_flow = { "vf", "sim/cockpit2/engine/indicators/fuel_flow_kg_sec" },
    power     = { "vf", "sim/cockpit2/engine/indicators/power_watts" },
    oil_temp  = { "vf", "sim/cockpit2/engine/indicators/oil_temperature_deg_C" },
    oil_press = { "vf", "sim/cockpit2/engine/indicators/oil_pressure_psi" },
    mixture   = { "vf", "sim/cockpit2/engine/actuators/mixture_ratio" },
    throttle  = { "vf", "sim/cockpit2/engine/actuators/throttle_ratio" },
    prop      = { "vf", "sim/cockpit2/engine/actuators/prop_ratio" },     -- Propellerhebel 0..1
    fuel_pump = { "vi", "sim/cockpit2/engine/actuators/fuel_pump_on" },   -- 0=aus, 1=an (high), 2=auto
    oat       = { "f",  "sim/weather/aircraft/temperature_ambient_deg_c" },
    press_alt = { "d",  "sim/flightmodel2/position/pressure_altitude" },  -- Druckhoehe in ft, fuer POH-Tabellen
    tas       = { "f",  "sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot" },
    m_total   = { "f",  "sim/flightmodel/weight/m_total" },
    m_fuel    = { "f",  "sim/flightmodel/weight/m_fuel_total" },
    -- Tanks als Einzelwerte: das Array m_fuel laesst FlyWithLua abstuerzen
    tank1     = { "f",  "sim/flightmodel/weight/m_fuel1" },             -- SR22: links
    tank2     = { "f",  "sim/flightmodel/weight/m_fuel2" },             -- SR22: rechts
    tank_sel  = { "i",  "sim/cockpit2/fuel/fuel_tank_selector" },       -- 0=zu, 1=links, 2=Mitte, 3=rechts, 4=alle, 5=hinten
    ap_hdg    = { "i",  "sim/cockpit2/autopilot/heading_mode" },
    ap_alt    = { "i",  "sim/cockpit2/autopilot/altitude_mode" },
    ap_alt_ft = { "f",  "sim/cockpit2/autopilot/altitude_dial_ft" },
    ap_ias    = { "f",  "sim/cockpit2/autopilot/airspeed_dial_kts" },
    ap_vs     = { "f",  "sim/cockpit2/autopilot/vvi_dial_fpm" },
    baro      = { "f",  "sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot" }
}) do
    local ref = XPLMFindDataRef(def[2])
    if ref == nil then
        logMsg("[Flightschool Logger] DataRef not found, logging 0: " .. def[2])
    else
        FS_ENG_REFS[key] = { def[1], ref }
    end
end

-- Werte aus dem Motormodell von SimCoders REP, Temperaturen laut DataRef-Namen in Grad F.
-- Ohne REP fehlen diese DataRefs, dann bleiben die Spalten leer.
-- Die CHT-Istwerte fehlen hier absichtlich: sie sind identisch mit CHT_CYL_deg_cel.
-- Der Typ ist nicht dokumentiert und wird daher hier ermittelt und ins Log geschrieben.
-- Bits von XPLMGetDataRefTypes: 1=int, 2=float, 4=double, 8=float-Array, 16=int-Array
for key, name in pairs({
    rep_target_cht   = "simcoders/rep/engine_0/target_CHTs_f",
    rep_tit          = "simcoders/rep/engine/turbo_0/tit_f",
    -- fuelline statt indicators/fuel/fuel_flow_0: letzteres gibt es nur in der B58, nicht in der SR22
    rep_fuel_flow    = "simcoders/rep/engine/fuelline/fuel_flow_0",                    -- Einheit nicht dokumentiert, Rohwert
    rep_peak_diff    = "simcoders/rep/engine_0/egt/avg_diff_from_peak_f",              -- Abstand zur Spitzen-EGT, Vorzeichen im Log pruefen
    rep_lambda       = "simcoders/rep/engine/combustion_0/avg_lambda",                 -- ueblich: unter 1 = fett, ueber 1 = mager
    rep_wastegate    = "simcoders/rep/engine/turbo_0/wastegate_ratio",                 -- Bedeutung von 0/1 nicht dokumentiert
    rep_boost_switch = "simcoders/rep/engine/electrical_fuelpump/tristate_switch_on_0", -- Schalterstellung im Cockpit: -1/0/1, 0=aus
    rep_boost_on     = "simcoders/rep/engine/electrical_fuelpump/on_0",                -- Pumpe laeuft: groesser 0
    rep_oil_temp     = "simcoders/rep/engine/oil/temp_f_0",
    rep_oil_press    = "simcoders/rep/engine/oil/press_psi_0"
}) do
    local ref = XPLMFindDataRef(name)
    if ref ~= nil then
        local types = XPLMGetDataRefTypes(ref) or 0
        local typ = nil
        if math.floor(types / 8) % 2 == 1 then typ = "vf"
        elseif math.floor(types / 2) % 2 == 1 then typ = "f"
        elseif math.floor(types / 4) % 2 == 1 then typ = "d"
        elseif math.floor(types / 16) % 2 == 1 then typ = "vi"
        elseif types % 2 == 1 then typ = "i"
        end
        if typ ~= nil then FS_ENG_REFS[key] = { typ, ref } end
        logMsg("[Flightschool Logger] REP DataRef " .. name .. " type=" .. tostring(types) .. " read as " .. tostring(typ))
    else
        logMsg("[Flightschool Logger] REP DataRef not found, column stays empty: " .. name)
    end
end

FS_KGS_TO_GPH = 3600 / 0.45359237 / 6      -- kg/s -> US-Gallonen/h, Avgas 6 lb/gal
FS_RATED_POWER_W = 315 * 745.69987         -- 100 % = 315 PS (hp), SR22 Turbo

--------------------------------------------------
-- STATE
--------------------------------------------------

FS_LOG_ACTIVE = false
FS_START_REQUEST = false
FS_STOP_REQUEST = false

FS_FILE = nil
FS_FILENAME = ""

FS_LAST_SAMPLE = 0
FS_SAMPLE_INTERVAL = 0.25

FS_LAST_FLUSH = 0
FS_FLUSH_INTERVAL = 5.0

FS_MIN_AIR_TIME = 180   -- Mindest-Flugzeit in der Luft (s), sonst wird das Log verworfen; 0 = immer behalten
FS_AIR_TIME = 0         -- bisherige Flugzeit im aktuellen Log (s)

FS_STATUS_TEXT = ""
FS_STATUS_UNTIL = 0
FS_STATUS_FROM = 0
FS_POPUP_ARMED = false   -- Start-Popup: Zeit laeuft erst ab dem ersten gezeichneten Bild

FS_XPLOG_NAME = SYSTEM_DIRECTORY .. "Log.txt"   -- hier meldet REP Schaeden
FS_XPLOG_POS = nil       -- bis hierhin wurde Log.txt schon gelesen (Bytes); nil = nicht lesbar

--------------------------------------------------
-- HELPERS
--------------------------------------------------

function fs_time()
    return os.clock()
end

function fs_stamp()
    return os.date("%Y%m%d_%H%M%S")
end

function fs_n(v)
    if v == nil then return 0 end
    return v
end

-- Einen Wert aus FS_ENG_REFS lesen; index nur fuer Arrays (Standard 0 = Motor 1).
-- Gibt nil zurueck, wenn der DataRef fehlt oder nicht lesbar ist.
function fs_read(key, index)
    local def = FS_ENG_REFS[key]
    if def == nil then return nil end
    local typ, ref = def[1], def[2]
    index = index or 0

    local ok, v
    if (typ == "f" or typ == "d" or typ == "i") and index > 0 then return nil end   -- Einzelwert hat nur Index 0

    if typ == "f" then
        ok, v = pcall(XPLMGetDataf, ref)
    elseif typ == "d" then
        ok, v = pcall(XPLMGetDatad, ref)
    elseif typ == "i" then
        ok, v = pcall(XPLMGetDatai, ref)
    else
        -- FlyWithLua gibt eine Tabelle zurueck, deren Schluessel beim Startindex beginnt
        ok, v = pcall(typ == "vi" and XPLMGetDatavi or XPLMGetDatavf, ref, index, 1)
        if ok and type(v) == "table" then v = v[index] end
    end

    if not ok or type(v) ~= "number" then return nil end
    return v
end

-- Motor-/Leistungsspalten als fertiger Textblock, Reihenfolge wie FS_ENG_HEADER.
-- CHT_CYL_deg_cel ist [16 Motoren][12 Zylinder]. FlyWithLua sieht es als flaches Array:
-- Index = Motor * 12 + Zylinder, fuer Motor 1 also 0..5 = Zylinder 1..6
-- (bestaetigt: Werte stimmen in der SR22 mit den REP-Zylinderwerten ueberein).
FS_ENG_HEADER = "cht_cyl1;cht_cyl2;cht_cyl3;cht_cyl4;cht_cyl5;cht_cyl6;egt;itt;fuel_flow_kg_s;fuel_flow_gph;power_w;power_pct;oil_temp;oil_press_psi;mixture;throttle;prop;fuel_pump;oat;press_alt_ft;tas_kt;m_total_kg;m_fuel_kg;tank1_kg;tank2_kg;tank_sel;ap_hdg_mode;ap_alt_mode;ap_alt_ft;ap_ias_kt;ap_vs_fpm;baro_inhg"

function fs_engine_columns()
    local ff = fs_n(fs_read("fuel_flow"))
    local pw = fs_n(fs_read("power"))

    return string.format(
        "%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.5f;%.1f;%.0f;%.1f;%.1f;%.1f;%.3f;%.3f;%.3f;%d;%.1f;%.0f;%.1f;%.1f;%.1f;%.2f;%.2f;%d;%d;%d;%.0f;%.0f;%.0f;%.2f",
        fs_n(fs_read("cht_cyl", 0)),
        fs_n(fs_read("cht_cyl", 1)),
        fs_n(fs_read("cht_cyl", 2)),
        fs_n(fs_read("cht_cyl", 3)),
        fs_n(fs_read("cht_cyl", 4)),
        fs_n(fs_read("cht_cyl", 5)),
        fs_n(fs_read("egt")),
        fs_n(fs_read("itt")),
        ff,
        ff * FS_KGS_TO_GPH,
        pw,
        pw / FS_RATED_POWER_W * 100,
        fs_n(fs_read("oil_temp")),
        fs_n(fs_read("oil_press")),
        fs_n(fs_read("mixture")),
        fs_n(fs_read("throttle")),
        fs_n(fs_read("prop")),
        fs_n(fs_read("fuel_pump")),
        fs_n(fs_read("oat")),
        fs_n(fs_read("press_alt")),
        fs_n(fs_read("tas")),
        fs_n(fs_read("m_total")),
        fs_n(fs_read("m_fuel")),
        fs_n(fs_read("tank1")),
        fs_n(fs_read("tank2")),
        fs_n(fs_read("tank_sel")),
        fs_n(fs_read("ap_hdg")),
        fs_n(fs_read("ap_alt")),
        fs_n(fs_read("ap_alt_ft")),
        fs_n(fs_read("ap_ias")),
        fs_n(fs_read("ap_vs")),
        fs_n(fs_read("baro"))
    )
end

-- Text fuer eine CSV-Spalte: keine Semikolons/Zeilenumbrueche
function fs_txt(v)
    return (tostring(v or ""):gsub("[;%c]", " "))
end

-- REP schreibt Schaeden nur in die Log.txt von X-Plane, z. B.
--   [REP 15:47:37] Damage - Engine oversquare Damage
-- Hier wird das aktuelle Dateiende gemerkt, damit nur neue Meldungen ins Log kommen.
function fs_xplog_start()
    FS_XPLOG_POS = nil
    local f = io.open(FS_XPLOG_NAME, "rb")
    if f == nil then
        logMsg("[Flightschool Logger] Log.txt not readable, no REP damage messages")
        return
    end
    FS_XPLOG_POS = f:seek("end")
    f:close()
end

-- Neue Schadensmeldungen seit dem letzten Aufruf, mehrere mit " | " getrennt, sonst "".
function fs_rep_damage()
    if FS_XPLOG_POS == nil then return "" end
    local f = io.open(FS_XPLOG_NAME, "rb")
    if f == nil then return "" end
    f:seek("set", FS_XPLOG_POS)
    local new = f:read("*a") or ""
    f:close()

    local found = {}
    -- nur vollstaendige Zeilen; eine angefangene Zeile kommt beim naechsten Mal dran
    for line in new:gmatch("([^\n]*)\n") do
        FS_XPLOG_POS = FS_XPLOG_POS + #line + 1
        local msg = line:match("^%[REP [%d:]+%] (.*)")
        if msg ~= nil then
            local low = msg:lower()
            if low:find("damage", 1, true) or low:find("failure", 1, true) or low:find("failing", 1, true) then
                found[#found + 1] = fs_txt((msg:gsub("%s+$", "")))
            end
        end
    end
    return table.concat(found, " | ")
end

-- REP-Spalten: Ziel-CHT 1-6 (vermutlich Endwert, auf den die CHT zulaeuft), TIT, Fuel Flow,
-- Abstand zur Spitzen-EGT, Lambda, Wastegate, Boost Pump, Oel und Schadensmeldungen. Fehlende Werte bleiben leer.
FS_REP_HEADER = "rep_target_cht1;rep_target_cht2;rep_target_cht3;rep_target_cht4;rep_target_cht5;rep_target_cht6;rep_tit;rep_fuel_flow;rep_peak_diff_f;rep_lambda;rep_wastegate;rep_boost_switch;rep_boost_on;rep_oil_temp_f;rep_oil_press_psi;rep_damage"

function fs_rep_columns()
    local cols = {}
    local function add(fmt, v)
        cols[#cols + 1] = (v ~= nil) and string.format(fmt, v) or ""
    end
    for i = 0, 5 do
        add("%.1f", fs_read("rep_target_cht", i))
    end
    add("%.1f", fs_read("rep_tit"))
    add("%.5f", fs_read("rep_fuel_flow"))
    add("%.1f", fs_read("rep_peak_diff"))
    add("%.3f", fs_read("rep_lambda"))
    add("%.3f", fs_read("rep_wastegate"))
    add("%.0f", fs_read("rep_boost_switch"))
    add("%.2f", fs_read("rep_boost_on"))
    add("%.1f", fs_read("rep_oil_temp"))
    add("%.1f", fs_read("rep_oil_press"))
    local ok, damage = pcall(fs_rep_damage)
    cols[#cols + 1] = ok and damage or ""
    return table.concat(cols, ";")
end

function fs_set_status(txt)
    FS_STATUS_TEXT = txt
    FS_STATUS_UNTIL = fs_time() + 4.0
    FS_STATUS_FROM = 0
    FS_POPUP_ARMED = false
    logMsg("[Flightschool Logger] " .. txt)
end

--------------------------------------------------
-- COMMAND CALLBACKS
-- Nur Flags. Keine Dateioperationen im Command.
--------------------------------------------------

function fs_toggle_command()
    if FS_LOG_ACTIVE then
        FS_STOP_REQUEST = true
        FS_START_REQUEST = false
        FS_STATUS_TEXT = "Flightschool Logger STOP requested"
    else
        FS_START_REQUEST = true
        FS_STOP_REQUEST = false
        FS_STATUS_TEXT = "Flightschool Logger START requested"
    end
    FS_STATUS_UNTIL = fs_time() + 2.0
    FS_STATUS_FROM = 0
    FS_POPUP_ARMED = false
    logMsg("[Flightschool Logger] TOGGLE command received")
end

--------------------------------------------------
-- FILE HANDLING
--------------------------------------------------

function fs_open_file()
    if FS_FILE ~= nil then return true end

    FS_FILENAME = SYSTEM_DIRECTORY .. "Output/Flightschool_Log_" .. fs_stamp() .. ".txt"

    local ok, file_or_err = pcall(function()
        return io.open(FS_FILENAME, "w")
    end)

    if not ok or file_or_err == nil then
        FS_FILE = nil
        fs_set_status("Flightschool Logger FILE ERROR")
        return false
    end

    FS_FILE = file_or_err
    FS_AIR_TIME = 0
    pcall(fs_xplog_start)

    pcall(function()
        FS_FILE:write("utc_sec;time_s;lat;lon;alt_msl_ft;agl_ft;ias_kt;gs_kt;vsi_fpm;pitch_deg;bank_deg;hdg_mag;wind_kt;wind_dir_mag;flaps;gear_handle;gear0;gear1;gear2;rpm1;rpm2;map1;map2;slip_deg;rudder;elevator;aileron;g;q_deg_s;wow_any;wow0;wow1;wow2;aircraft;registration;brake_l;brake_r;ap_on;" .. FS_ENG_HEADER .. ";" .. FS_REP_HEADER .. "\n")
        FS_FILE:flush()
    end)

    return true
end

function fs_close_file()
    if FS_FILE ~= nil then
        pcall(function()
            FS_FILE:flush()
            FS_FILE:close()
        end)
        FS_FILE = nil

        -- Zu kurzer Flug: nur die eben geschlossene, eigene Logdatei loeschen
        if FS_AIR_TIME < FS_MIN_AIR_TIME then
            local ok, err = os.remove(FS_FILENAME)
            if ok then
                logMsg("[Flightschool Logger] Log discarded, flight too short")
                return true
            end
            logMsg("[Flightschool Logger] Could not delete log: " .. tostring(err))
        end
    end
    return false
end

function fs_start_logger_deferred()
    if FS_LOG_ACTIVE then
        fs_set_status("Flightschool Logger already running")
        return
    end

    if fs_open_file() then
        FS_LOG_ACTIVE = true
        FS_LAST_SAMPLE = fs_time()
        FS_LAST_FLUSH = fs_time()
        fs_set_status("Flightschool Logger START")
    end
end

function fs_stop_logger_deferred()
    if not FS_LOG_ACTIVE then
        fs_set_status("Flightschool Logger already stopped")
        return
    end

    FS_LOG_ACTIVE = false
    if fs_close_file() then
        fs_set_status("Flightschool Logger STOP - not saved (flight too short)")
    else
        fs_set_status("Flightschool Logger STOP - log saved")
    end
end

function fs_process_requests()
    if FS_START_REQUEST then
        FS_START_REQUEST = false
        fs_start_logger_deferred()
    end

    if FS_STOP_REQUEST then
        FS_STOP_REQUEST = false
        fs_stop_logger_deferred()
    end
end

--------------------------------------------------
-- SAMPLE LOGGING
--------------------------------------------------

function fs_log_sample()
    if not FS_LOG_ACTIVE then return end
    if FS_FILE == nil then return end

    if FS_SIM_PAUSED == 1 then
    	return
    end

    local t = fs_time()

    if t - FS_LAST_SAMPLE < FS_SAMPLE_INTERVAL then
        return
    end

    -- Flugzeit in der Luft; Begrenzung auf 2 s, damit Pausen nicht mitzaehlen
    if FS_ONGROUND_ANY == 0 then
        FS_AIR_TIME = FS_AIR_TIME + math.min(t - FS_LAST_SAMPLE, 2.0)
    end

    FS_LAST_SAMPLE = t

	local agl_ft = FS_AGL_M * 3.28084
	local alt_msl_ft = FS_ALT_MSL_M * 3.28084
	local gs_kt = FS_GS_MS * 1.94384
	local wind_kt = FS_WIND_SPEED_MS * 1.94384
	-- Missweisung = mag - true, damit Wind und Kurs dieselbe Bezugsrichtung haben
	local wind_dir_mag = (FS_WIND_DIR_TRUE + FS_HDG_MAG - FS_HDG_TRUE) % 360

    pcall(function()
        FS_FILE:write(string.format(
            "%.0f;%.2f;%.7f;%.7f;%.1f;%.1f;%.1f;%.1f;%.0f;%.2f;%.2f;%.1f;%.1f;%.1f;%.2f;%d;%.2f;%.2f;%.2f;%.0f;%.0f;%.1f;%.1f;%.2f;%.3f;%.3f;%.3f;%.3f;%.2f;%d;%d;%d;%d;%s;%s;%.2f;%.2f;%d;%s;%s\n",
            FS_ZULU_TIME_SEC,
	    t,
	    FS_LAT,
	    FS_LON,
	    alt_msl_ft,
	    agl_ft,
	    FS_IAS,
            gs_kt,
            FS_VSI_FPM,
            FS_PITCH_DEG,
            FS_BANK_DEG,
            FS_HDG_MAG,
            wind_kt,
            wind_dir_mag,
            FS_FLAPS_RATIO,
            FS_GEAR_HANDLE,
            fs_n(FS_GEAR_DEPLOY[0]),
            fs_n(FS_GEAR_DEPLOY[1]),
            fs_n(FS_GEAR_DEPLOY[2]),
            fs_n(FS_RPM[0]),
            fs_n(FS_RPM[1]),
            fs_n(FS_MAP[0]),
            fs_n(FS_MAP[1]),
            FS_SLIP_DEG,
            FS_RUDDER_IN,
            FS_ELEV_IN,
            FS_AIL_IN,
            FS_G_NORMAL,
            FS_Q_DEGS,
            FS_ONGROUND_ANY,
            fs_n(FS_GEAR_WOW[0]),
            fs_n(FS_GEAR_WOW[1]),
            fs_n(FS_GEAR_WOW[2]),
            fs_txt(PLANE_ICAO),
            fs_txt(PLANE_TAILNUMBER),
            FS_BRAKE_L,
            FS_BRAKE_R,
            FS_AP_ON,
            fs_engine_columns(),
            fs_rep_columns()
        ))
    end)

    if t - FS_LAST_FLUSH > FS_FLUSH_INTERVAL then
        FS_LAST_FLUSH = t
        pcall(function()
            FS_FILE:flush()
        end)
    end
end

--------------------------------------------------
-- DISPLAY
--------------------------------------------------

function fs_draw_status()
    if FS_STATUS_TEXT == "" then return end

    -- Start-Popup wie bei Incidents: 5 s warten, dann 8 s anzeigen
    if FS_POPUP_ARMED then
        FS_STATUS_FROM = fs_time() + 5.0
        FS_STATUS_UNTIL = fs_time() + 13.0
        FS_POPUP_ARMED = false
    end

    local now = fs_time()
    if now < FS_STATUS_FROM or now > FS_STATUS_UNTIL then return end

    -- Position: rechts, direkt unter dem Incidents-Popup
    -- (dessen Unterkante liegt bei max. 605 px unter dem oberen Rand)
    local x = 1200
    local y = 450

    if SCREEN_WIDTH ~= nil then
        x = SCREEN_WIDTH - 410
    end

    if SCREEN_HEIGHT ~= nil then
        y = SCREEN_HEIGHT - 630
    elseif SCREEN_HIGHT ~= nil then
        y = SCREEN_HIGHT - 630
    end

    draw_string(x, y, FS_STATUS_TEXT)
end

--------------------------------------------------
-- COMMANDS
-- NICHT UMBENENNEN
--------------------------------------------------

create_command(
    "FlyWithLua/Flightschool/ToggleTelemetryLogger",
    "Starts/stops logging Flightschool telemetry",
    "fs_toggle_command()",
    "",
    ""
)

--------------------------------------------------
-- SCHEDULER
--------------------------------------------------

do_often("fs_process_requests()")
do_often("fs_log_sample()")
do_every_draw("fs_draw_status()")
do_on_exit("fs_close_file()")

-- AUTO START LOGGER AFTER AIRCRAFT LOAD
fs_start_logger_deferred()
FS_POPUP_ARMED = true

logMsg("[Flightschool Logger] Script loaded")