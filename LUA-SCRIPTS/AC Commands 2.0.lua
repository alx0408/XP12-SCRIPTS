---------------------------------------------------------------------
-- AIRCRAFT COMMAND STANDARD MAPPING
---------------------------------------------------------------------

-- Create some lua-commands for similar joystick and keyboard-mapping
-- with different aircraft; XP-commands only no hardware enhancement
-- Key Mapping-Path is AircraftCommands
--
-- 2.0: AirCon toggle, SR22-only commands (cabin temp, alternate air)
--      and long-press commands (short press = command A on release,
--      hold >= 1 s = command B, fired while still held).
--      Command names of 1.1 are unchanged.

---------------------------------------------------------------------
-- GLOBAL STATE
---------------------------------------------------------------------

AIRCRAFT_PROFILE = "DEFAULT"

REV1_ACTIVE = false
REV2_ACTIVE = false

----------------------------------------------------------------------
-- AIRCRAFT LOAD HOOK
----------------------------------------------------------------------

if type(do_on_aircraft_load) ~= "function" then
    if type(do_on_aircraft_load_once) == "function" then
        do_on_aircraft_load = do_on_aircraft_load_once
    elseif type(do_on_new_aircraft) == "function" then
        do_on_aircraft_load = do_on_new_aircraft
    else
        function do_on_aircraft_load(code)
            if type(code) == "string" then
                if type(do_string) == "function" then
                    do_string(code)
                else
                    local f = loadstring(code)
                    if type(f) == "function" then f() end
                end
            end
        end
    end
end

----------------------------------------------------------------------
-- AIRCRAFT IDENTIFICATION
----------------------------------------------------------------------

function identify_aircraft()
    local descr = get("sim/aircraft/view/acf_descrip")

    local icao = PLANE_ICAO
    if type(icao) ~= "string" or icao == "" then
        icao = get("sim/aircraft/view/acf_ICAO")
    end

    if type(descr) ~= "string" then descr = "" end
    if type(icao)  ~= "string" then icao  = "" end

    AIRCRAFT_PROFILE = "DEFAULT"

    if icao == "C172" then
        AIRCRAFT_PROFILE = "C172"
    elseif icao == "SR22" then
        AIRCRAFT_PROFILE = "SR22"
    elseif icao == "BE58" then
        AIRCRAFT_PROFILE = "BE58"
    elseif icao == "A20N" then
        AIRCRAFT_PROFILE = "A20N"
    end
end

identify_aircraft()
do_on_aircraft_load("identify_aircraft()")


---------------------------------------------------------------------
-- Replay OFF + Pause OFF
---------------------------------------------------------------------

function replay_off_unpause()
    command_once("sim/replay/replay_off")
    command_once("sim/operation/pause_off")
end

create_command(
    "FlyWithLua/Replay_OFF_and_Unpause",
    "Replay OFF and unpause simulator",
    "replay_off_unpause()",
    "",
    ""
)

---------------------------------------------------------------------
-- REVERSER ENGINE 1
---------------------------------------------------------------------

create_command(
    "FlyWithLua/AircraftCommands/Reverser 1",
    "Reverser 1",
    [[
        if not REV1_ACTIVE then
            command_once("sim/engines/thrust_reverse_toggle_1")
            REV1_ACTIVE = true
        end
    ]],
    "",
    [[
        if REV1_ACTIVE then
            command_once("sim/engines/thrust_reverse_toggle_1")
            REV1_ACTIVE = false
        end
    ]]
)

----------------------------------------------------------------------
-- REVERSER ENGINE 2
----------------------------------------------------------------------

create_command(
    "FlyWithLua/AircraftCommands/Reverser 2",
    "Reverser 2",
    [[
        if not REV2_ACTIVE then
            command_once("sim/engines/thrust_reverse_toggle_2")
            REV2_ACTIVE = true
        end
    ]],
    "",
    [[
        if REV2_ACTIVE then
            command_once("sim/engines/thrust_reverse_toggle_2")
            REV2_ACTIVE = false
        end
    ]]
)

---------------------------------------------------------------------
-- FEATHER ENGINE 1 -- BE58 ONLY
---------------------------------------------------------------------

ENGN_PROP = dataref_table("sim/flightmodel/engine/ENGN_prop")

create_command(
    "FlyWithLua/AircraftCommands/Feather 1",
    "Feather 1",
    [[
        if AIRCRAFT_PROFILE ~= "BE58" then return end
        ENGN_PROP[0] = 73.29
    ]],
    "",
    ""
)

----------------------------------------------------------------------
-- FEATHER ENGINE 2 -- BE58 ONLY
----------------------------------------------------------------------

create_command(
    "FlyWithLua/AircraftCommands/Feather 2",
    "Feather 2",
    [[
        if AIRCRAFT_PROFILE ~= "BE58" then return end
        ENGN_PROP[1] = 73.29
    ]],
    "",
    ""
)

---------------------------------------------------------------------
-- AP HDG+NAV ARMED COMBO -- COMBO C172 ONLY
---------------------------------------------------------------------

HDG_NAV_WINDOW = 0.5
HDG_NAV_COOLDOWN = 0.6

last_hdg = -1
last_nav = -1
last_combo_fire = -1

dataref("t", "sim/time/total_running_time_sec", "readonly")

function hdg_pressed()
    if AIRCRAFT_PROFILE ~= "C172" then return end
    last_hdg = t
    check_hdg_nav()
end

function nav_pressed()
    if AIRCRAFT_PROFILE ~= "C172" then return end
    last_nav = t
    check_hdg_nav()
end

function check_hdg_nav()
    if AIRCRAFT_PROFILE ~= "C172" then return end
    if last_hdg < 0 or last_nav < 0 then return end

    if last_combo_fire >= 0 and (t - last_combo_fire) < HDG_NAV_COOLDOWN then
        return
    end

    if math.abs(last_hdg - last_nav) <= HDG_NAV_WINDOW then
        command_once("sim/autopilot/hdg_nav")
        last_combo_fire = t
        last_hdg = -1
        last_nav = -1
    end
end

create_command(
    "FlyWithLua/AircraftCommands/NavMapper",
    "AP NAV Mode (for combo mapping)",
    [[
        command_once("sim/autopilot/NAV")
        nav_pressed()
    ]],
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/HeadingMapper",
    "AP HDG Mode (for combo mapping)",
    [[
        command_once("sim/autopilot/heading")
        hdg_pressed()
    ]],
    "",
    ""
)


---------------------------------------------------------------------
-- AIR CONDITIONING TOGGLE
---------------------------------------------------------------------

function aircon_toggle()
    local on = get("sim/cockpit2/pressurization/actuators/air_cond_on")
    if on ~= nil and on ~= 0 then
        command_once("sim/pressurization/aircond_off")
    else
        command_once("sim/pressurization/aircond_on")
    end
end

create_command(
    "FlyWithLua/AircraftCommands/AirCon toggle",
    "Air conditioning ON/OFF toggle",
    "aircon_toggle()",
    "",
    ""
)

---------------------------------------------------------------------
-- CABIN TEMP CONTROL UP / DOWN -- SR22 ONLY
---------------------------------------------------------------------
-- laminar/sr22/temp_control: 0 = cold/off ... 1 = max, step 0.1

SR22_TEMP_STEP = 0.1

function sr22_temp_step(dir)
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    local v = get("laminar/sr22/temp_control")
    if type(v) ~= "number" then return end
    v = v + dir * SR22_TEMP_STEP
    v = math.floor(v * 10 + 0.5) / 10      -- avoid float drift
    if v < 0 then v = 0 end
    if v > 1 then v = 1 end
    set("laminar/sr22/temp_control", v)
end

create_command(
    "FlyWithLua/AircraftCommands/SR22 Temp up",
    "SR22: cabin temp control +0.1",
    "sr22_temp_step(1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22 Temp down",
    "SR22: cabin temp control -0.1",
    "sr22_temp_step(-1)",
    "",
    ""
)

---------------------------------------------------------------------
-- ALTERNATE AIR PUSH / PULL -- SR22 ONLY
---------------------------------------------------------------------
-- laminar/sr22/alt_air_pull: slider, 0 = fully closed, 1 = fully open

function sr22_alt_air_set(v)
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    set("laminar/sr22/alt_air_pull", v)
end

create_command(
    "FlyWithLua/AircraftCommands/SR22 Alternate Air push",
    "SR22: alternate air push (closed, 0)",
    "sr22_alt_air_set(0)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22 Alternate Air pull",
    "SR22: alternate air pull (open, 1)",
    "sr22_alt_air_set(1)",
    "",
    ""
)

---------------------------------------------------------------------
-- LONG-PRESS COMMANDS
---------------------------------------------------------------------
-- Short press (< LP_HOLD s): 'short' command fires on key release.
-- Long press (>= LP_HOLD s): 'long' command fires while still held;
--                            nothing more happens on release.
-- Empty string = no action for that press length.
-- profile = "SR22": command only active in the SR22 (uses laminar/sr22 cmds).

LP_HOLD = 1.0

LP_DEFS = {
    -- id                    short command                          long command                            profile
    TKS_OFF_ON       = { short = "laminar/sr22/switch/ice_protect_off",  long = "laminar/sr22/switch/ice_protect_on",   profile = "SR22",
                         name = "LP TKS OFF - ON",              desc = "Short: TKS OFF / Long: TKS ON (SR22)" },
    TKS_NORM_HIGH    = { short = "laminar/sr22/switch/ice_protect_norm", long = "laminar/sr22/switch/ice_protect_high", profile = "SR22",
                         name = "LP TKS NORM - HIGH",           desc = "Short: TKS NORM / Long: TKS HIGH (SR22)" },
    TKS_PUMP         = { short = "sim/ice/tks_bkup_off",                 long = "sim/ice/tks_bkup_on",
                         name = "LP TKS Pump OFF - MAN",        desc = "Short: TKS backup pump OFF / Long: TKS backup pump MAN" },
    WINDOW_HEAT      = { short = "sim/ice/window_heat_off",              long = "sim/ice/window_heat_on",
                         name = "LP Window Heat OFF - ON",      desc = "Short: window heat OFF / Long: window heat ON" },
    BATTERIES        = { short = "",                                     long = "sim/electrical/batteries_toggle",
                         name = "LP Batteries toggle",          desc = "Short: - / Long: batteries toggle all" },
    GEN1             = { short = "sim/electrical/generator_1_on",        long = "sim/electrical/generator_1_off",
                         name = "LP Generator 1 ON - OFF",      desc = "Short: generator 1 ON / Long: generator 1 OFF" },
    GEN2             = { short = "sim/electrical/generator_2_on",        long = "sim/electrical/generator_2_off",
                         name = "LP Generator 2 ON - OFF",      desc = "Short: generator 2 ON / Long: generator 2 OFF" },
    AVIONICS         = { short = "sim/systems/avionics_on",              long = "sim/systems/avionics_off",
                         name = "LP Avionics ON - OFF",         desc = "Short: avionics ON / Long: avionics OFF" },
    COM1             = { short = "sim/audio_panel/monitor_audio_com1",   long = "sim/audio_panel/transmit_audio_com1",
                         name = "LP COM1 monitor - transmit",   desc = "Short: COM1 monitor / Long: COM1 transmit" },
    COM2             = { short = "sim/audio_panel/monitor_audio_com2",   long = "sim/audio_panel/transmit_audio_com2",
                         name = "LP COM2 monitor - transmit",   desc = "Short: COM2 monitor / Long: COM2 transmit" },
    IGN_DN_FUEL_L    = { short = "sim/ignition/ignition_down_1",         long = "laminar/sr22/fuel_sel_left_select",    profile = "SR22",
                         name = "LP Ignition DOWN - Fuel Sel LEFT",  desc = "Short: ignition 1 down / Long: fuel selector left (SR22)" },
    IGN_UP_FUEL_R    = { short = "sim/ignition/ignition_up_1",           long = "laminar/sr22/fuel_sel_right_select",   profile = "SR22",
                         name = "LP Ignition UP - Fuel Sel RIGHT",   desc = "Short: ignition 1 up / Long: fuel selector right (SR22)" },
    OXY              = { short = "sim/oxy/crew_valve_on",                long = "sim/oxy/crew_valve_off",
                         name = "LP Oxy ON - OFF",              desc = "Short: crew oxygen ON / Long: crew oxygen OFF" },
    PARACHUTE        = { short = "",                                     long = "sim/flight_controls/deploy_parachute",
                         name = "LP Deploy Parachute",          desc = "Short: - / Long: deploy parachute" },
}

LP_PRESS_T = {}
LP_FIRED   = {}

local function lp_active(def)
    return def.profile == nil or def.profile == AIRCRAFT_PROFILE
end

function lp_begin(id)
    LP_PRESS_T[id] = os.clock()
    LP_FIRED[id]   = false
end

function lp_hold(id)
    local def = LP_DEFS[id]
    if not def or LP_FIRED[id] or not LP_PRESS_T[id] then return end
    if os.clock() - LP_PRESS_T[id] >= LP_HOLD then
        LP_FIRED[id] = true
        if lp_active(def) and def.long ~= "" then command_once(def.long) end
    end
end

function lp_end(id)
    local def = LP_DEFS[id]
    if def and LP_PRESS_T[id] and not LP_FIRED[id] then
        if os.clock() - LP_PRESS_T[id] >= LP_HOLD then
            -- held long enough but no hold callback in between: treat as long
            if lp_active(def) and def.long ~= "" then command_once(def.long) end
        else
            if lp_active(def) and def.short ~= "" then command_once(def.short) end
        end
    end
    LP_PRESS_T[id] = nil
    LP_FIRED[id]   = false
end

for id, def in pairs(LP_DEFS) do
    create_command(
        "FlyWithLua/AircraftCommands/" .. def.name,
        def.desc,
        "lp_begin('" .. id .. "')",
        "lp_hold('" .. id .. "')",
        "lp_end('" .. id .. "')"
    )
end
