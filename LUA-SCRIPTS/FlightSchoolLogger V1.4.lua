-- Flightschool Telemetry Logger
-- Output: X-Plane 12/Output/Flightschool_Log_YYYYMMDD_HHMMSS.txt
--
-- Zweck: Aufzeichnung der Flugdaten von Trainingsfluegen, ca. 1 Zeile pro Sekunde (do_often).
-- Bewusst NICHT Aufgabe dieses Scripts:
--   - Landung (Sinkrate, G beim Aufsetzen): wird mit LandingRate gemessen.
--     Die LANDING_SUMMARY-Zeile hier ist wegen des 1-s-Takts nur ein grober Anhaltswert.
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
dataref("FS_QDOT_DEGS2", "sim/flightmodel/position/Q_dot", "readonly")
dataref("FS_ONGROUND_ANY", "sim/flightmodel/failures/onground_any", "readonly")
dataref("FS_SIM_PAUSED", "sim/time/paused", "readonly")
dataref("FS_ZULU_TIME_SEC", "sim/time/zulu_time_sec", "readonly")

-- Wind am Flugzeug: Staerke in m/s, Richtung rechtweisend (wird beim Schreiben umgerechnet)
dataref("FS_WIND_SPEED_MS", "sim/weather/aircraft/wind_now_speed_msc", "readonly")
dataref("FS_WIND_DIR_TRUE", "sim/weather/aircraft/wind_now_direction_degt", "readonly")

-- Bremspedale 0..1, Autopilot 0/1
dataref("FS_BRAKE_L", "sim/cockpit2/controls/left_brake_ratio", "readonly")
dataref("FS_BRAKE_R", "sim/cockpit2/controls/right_brake_ratio", "readonly")
dataref("FS_AP_ON", "sim/cockpit2/autopilot/autopilot_on", "readonly")

FS_RPM = dataref_table("sim/cockpit2/engine/indicators/prop_speed_rpm")
FS_MAP = dataref_table("sim/cockpit2/engine/indicators/MPR_in_hg")
FS_GEAR_DEPLOY = dataref_table("sim/flightmodel2/gear/deploy_ratio")
FS_GEAR_WOW = dataref_table("sim/flightmodel2/gear/on_ground")

-- Motor-, Leistungs- und Autopilot-Daten (nur Motor 1 = Index 0).
-- Nur die Referenz wird hier geholt, gelesen wird erst beim Schreiben einer Zeile.
-- { Typ, DataRef }: "f"/"i" = Einzelwert float/int, "vf"/"vi" = Array float/int
--
-- EINHEITEN: Temperaturen werden als Rohwerte geloggt. Laut DataRef-Liste ist nur
-- CHT_deg_cel und die Aussentemperatur immer Celsius. CHT_CYL, EGT, ITT und
-- oil_temperature liefern je nach Flugzeug C ODER F, trotz "deg_cel"/"deg_C" im Namen.
FS_ENG_REFS = {}
for key, def in pairs({
    cht       = { "vf", "sim/cockpit2/engine/indicators/CHT_deg_cel" },
    cht_cyl   = { "vf", "sim/cockpit2/engine/indicators/CHT_CYL_deg_cel" },
    egt       = { "vf", "sim/cockpit2/engine/indicators/EGT_deg_cel" },
    itt       = { "vf", "sim/cockpit2/engine/indicators/ITT_deg_cel" },   -- vermutlich TIT
    fuel_flow = { "vf", "sim/cockpit2/engine/indicators/fuel_flow_kg_sec" },
    power     = { "vf", "sim/cockpit2/engine/indicators/power_watts" },
    oil_temp  = { "vf", "sim/cockpit2/engine/indicators/oil_temperature_deg_C" },
    oil_press = { "vf", "sim/cockpit2/engine/indicators/oil_pressure_psi" },
    mixture   = { "vf", "sim/cockpit2/engine/actuators/mixture_ratio" },
    throttle  = { "vf", "sim/cockpit2/engine/actuators/throttle_ratio" },
    fuel_pump = { "vi", "sim/cockpit2/engine/actuators/fuel_pump_on" },   -- 0=aus, 1=an (high), 2=auto
    oat       = { "f",  "sim/weather/aircraft/temperature_ambient_deg_c" },
    tas       = { "f",  "sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot" },
    m_total   = { "f",  "sim/flightmodel/weight/m_total" },
    m_fuel    = { "f",  "sim/flightmodel/weight/m_fuel_total" },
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

-- Werte aus dem Motormodell von SimCoders REP, laut DataRef-Namen in Grad F.
-- Ohne REP fehlen diese DataRefs, dann steht in den Spalten 0.
-- Der Typ ist nicht dokumentiert und wird daher hier ermittelt und ins Log geschrieben.
-- Bits von XPLMGetDataRefTypes: 1=int, 2=float, 4=double, 8=float-Array, 16=int-Array
for key, name in pairs({
    rep_cht        = "simcoders/rep/engine_0/CHTs_f",
    rep_target_cht = "simcoders/rep/engine_0/target_CHTs_f",
    rep_tit        = "simcoders/rep/engine/turbo_0/tit_f"
}) do
    local ref = XPLMFindDataRef(name)
    if ref ~= nil then
        local types = XPLMGetDataRefTypes(ref) or 0
        local typ = nil
        if math.floor(types / 8) % 2 == 1 then typ = "vf"
        elseif math.floor(types / 2) % 2 == 1 then typ = "f"
        end
        if typ ~= nil then FS_ENG_REFS[key] = { typ, ref } end
        logMsg("[Flightschool Logger] REP DataRef " .. name .. " type=" .. tostring(types) .. " read as " .. tostring(typ))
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

FS_WAS_AIRBORNE = true
FS_IN_LANDING_WINDOW = false
FS_TD_TIME = 0
FS_TD_VSI = 0
FS_TD_G = 0
FS_PEAK_G = 0
FS_BOUNCE = false

FS_LEFT_MAIN_TD = nil
FS_RIGHT_MAIN_TD = nil
FS_NOSE_TD = nil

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
    if (typ == "f" or typ == "i") and index > 0 then return nil end   -- Einzelwert hat nur Index 0

    if typ == "f" then
        ok, v = pcall(XPLMGetDataf, ref)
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
-- Annahme (nicht offiziell dokumentiert, im Sim pruefen): Index = Motor * 12 + Zylinder,
-- fuer Motor 1 also 0..5 = Zylinder 1..6. Waere die Reihenfolge andersherum, haette nur
-- cht_cyl1 einen echten Wert und cht_cyl2..6 kaemen von den Motoren 2..6.
FS_ENG_HEADER = "cht;cht_cyl1;cht_cyl2;cht_cyl3;cht_cyl4;cht_cyl5;cht_cyl6;egt;itt;fuel_flow_kg_s;fuel_flow_gph;power_w;power_pct;oil_temp;oil_press_psi;mixture;throttle;fuel_pump;oat;tas_kt;m_total_kg;m_fuel_kg;ap_hdg_mode;ap_alt_mode;ap_alt_ft;ap_ias_kt;ap_vs_fpm;baro_inhg"

function fs_engine_columns()
    local ff = fs_n(fs_read("fuel_flow"))
    local pw = fs_n(fs_read("power"))

    return string.format(
        "%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.1f;%.5f;%.1f;%.0f;%.1f;%.1f;%.1f;%.3f;%.3f;%d;%.1f;%.1f;%.1f;%.1f;%d;%d;%.0f;%.0f;%.0f;%.2f",
        fs_n(fs_read("cht")),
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
        fs_n(fs_read("fuel_pump")),
        fs_n(fs_read("oat")),
        fs_n(fs_read("tas")),
        fs_n(fs_read("m_total")),
        fs_n(fs_read("m_fuel")),
        fs_n(fs_read("ap_hdg")),
        fs_n(fs_read("ap_alt")),
        fs_n(fs_read("ap_alt_ft")),
        fs_n(fs_read("ap_ias")),
        fs_n(fs_read("ap_vs")),
        fs_n(fs_read("baro"))
    )
end

-- REP-Spalten: Zylinder-CHT 1-6, Ziel-CHT 1-6 (vermutlich Endwert, auf den die CHT zulaeuft), TIT
FS_REP_HEADER = "rep_cht1;rep_cht2;rep_cht3;rep_cht4;rep_cht5;rep_cht6;rep_target_cht1;rep_target_cht2;rep_target_cht3;rep_target_cht4;rep_target_cht5;rep_target_cht6;rep_tit"

function fs_rep_columns()
    local cols = {}
    for _, key in ipairs({ "rep_cht", "rep_target_cht" }) do
        for i = 0, 5 do
            cols[#cols + 1] = string.format("%.1f", fs_n(fs_read(key, i)))
        end
    end
    cols[#cols + 1] = string.format("%.1f", fs_n(fs_read("rep_tit")))
    return table.concat(cols, ";")
end

-- Text fuer eine CSV-Spalte: keine Semikolons/Zeilenumbrueche
function fs_txt(v)
    return (tostring(v or ""):gsub("[;%c]", " "))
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

    pcall(function()
        FS_FILE:write("utc_sec;time_s;phase;lat;lon;alt_msl_ft;agl_ft;ias_kt;gs_kt;vsi_fpm;pitch_deg;bank_deg;hdg_mag;wind_kt;wind_dir_mag;flaps;gear_handle;gear0;gear1;gear2;rpm1;rpm2;map1;map2;slip_deg;rudder;elevator;aileron;g;q_deg_s;qdot_deg_s2;wow_any;wow0;wow1;wow2;aircraft;registration;brake_l;brake_r;ap_on;" .. FS_ENG_HEADER .. ";" .. FS_REP_HEADER .. "\n")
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
-- LANDING DETECTION
--------------------------------------------------

function fs_reset_landing_state()
    FS_IN_LANDING_WINDOW = false
    FS_TD_TIME = 0
    FS_TD_VSI = 0
    FS_TD_G = 0
    FS_PEAK_G = 0
    FS_BOUNCE = false
    FS_LEFT_MAIN_TD = nil
    FS_RIGHT_MAIN_TD = nil
    FS_NOSE_TD = nil
end

function fs_write_landing_summary()
    if FS_FILE == nil then return end

    local main_delta = -1
    if FS_LEFT_MAIN_TD ~= nil and FS_RIGHT_MAIN_TD ~= nil then
        main_delta = math.abs(FS_LEFT_MAIN_TD - FS_RIGHT_MAIN_TD)
    end

    local nose_delay = -1
    local first_main = nil

    if FS_LEFT_MAIN_TD ~= nil and FS_RIGHT_MAIN_TD ~= nil then
        first_main = math.min(FS_LEFT_MAIN_TD, FS_RIGHT_MAIN_TD)
    elseif FS_LEFT_MAIN_TD ~= nil then
        first_main = FS_LEFT_MAIN_TD
    elseif FS_RIGHT_MAIN_TD ~= nil then
        first_main = FS_RIGHT_MAIN_TD
    end

    if first_main ~= nil and FS_NOSE_TD ~= nil then
        nose_delay = FS_NOSE_TD - first_main
    end

    pcall(function()
        FS_FILE:write(string.format(
            "LANDING_SUMMARY;td_vsi_fpm=%.0f;td_g=%.2f;peak_g_10s=%.2f;main_gear_delta_s=%.2f;nose_delay_s=%.2f;bounce=%s\n",
            FS_TD_VSI,
            FS_TD_G,
            FS_PEAK_G,
            main_delta,
            nose_delay,
            tostring(FS_BOUNCE)
        ))
    end)
end

function fs_update_landing()
    local t = fs_time()
    local agl_ft = FS_AGL_M * 3.28084
    local airborne = (FS_ONGROUND_ANY == 0 and agl_ft > 5)

    if airborne and agl_ft > 300 then
        FS_WAS_AIRBORNE = true
        if not FS_IN_LANDING_WINDOW then
            fs_reset_landing_state()
        end
    end

    if FS_WAS_AIRBORNE and FS_ONGROUND_ANY == 1 and agl_ft < 15 then
        FS_WAS_AIRBORNE = false
        FS_IN_LANDING_WINDOW = true
        FS_TD_TIME = t
        FS_TD_VSI = FS_VSI_FPM
        FS_TD_G = FS_G_NORMAL
        FS_PEAK_G = FS_G_NORMAL
    end

    if FS_IN_LANDING_WINDOW then
        if FS_G_NORMAL > FS_PEAK_G then
            FS_PEAK_G = FS_G_NORMAL
        end

        if fs_n(FS_GEAR_WOW[0]) == 1 and FS_NOSE_TD == nil then FS_NOSE_TD = t end
        if fs_n(FS_GEAR_WOW[1]) == 1 and FS_LEFT_MAIN_TD == nil then FS_LEFT_MAIN_TD = t end
        if fs_n(FS_GEAR_WOW[2]) == 1 and FS_RIGHT_MAIN_TD == nil then FS_RIGHT_MAIN_TD = t end

        if t - FS_TD_TIME < 10 then
            if FS_ONGROUND_ANY == 0 and agl_ft > 3 then
                FS_BOUNCE = true
            end
        else
            fs_write_landing_summary()
            fs_reset_landing_state()
        end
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
    fs_update_landing()

	local agl_ft = FS_AGL_M * 3.28084
	local alt_msl_ft = FS_ALT_MSL_M * 3.28084
	local gs_kt = FS_GS_MS * 1.94384
	local wind_kt = FS_WIND_SPEED_MS * 1.94384
	-- Missweisung = mag - true, damit Wind und Kurs dieselbe Bezugsrichtung haben
	local wind_dir_mag = (FS_WIND_DIR_TRUE + FS_HDG_MAG - FS_HDG_TRUE) % 360

    pcall(function()
        FS_FILE:write(string.format(
            "%.0f;%.2f;SAMPLE;%.7f;%.7f;%.1f;%.1f;%.1f;%.1f;%.0f;%.2f;%.2f;%.1f;%.1f;%.1f;%.2f;%d;%.2f;%.2f;%.2f;%.0f;%.0f;%.1f;%.1f;%.2f;%.3f;%.3f;%.3f;%.3f;%.2f;%.2f;%d;%d;%d;%d;%s;%s;%.2f;%.2f;%d;%s;%s\n",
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
            FS_QDOT_DEGS2,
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