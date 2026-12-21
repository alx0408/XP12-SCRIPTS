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
-- 2.1: Batteries ON / OFF (all aircraft), ice light ON / OFF (B58, SR22),
--      pilot and copilot flood light ON / OFF (SR22),
--      alternate air toggle (SR22), LP_Batteries_toggle is now
--      short = batteries ON, long = batteries OFF,
--      light dimmer for a rotary switch with select button (SR22, B58),
--      LP_Oxy_toggle (long press = crew oxygen toggle),
--      Oxy_toggle (Lua toggle from valve state, fallback for LP_Oxy_toggle).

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
-- BATTERIES ON / OFF -- ALL AIRCRAFT
---------------------------------------------------------------------
-- battery_on: index 0 = battery 1, index 1 = battery 2; 1 = on, 0 = off

BATTERY_ON = dataref_table("sim/cockpit2/electrical/battery_on")

function batteries_set(v)
    BATTERY_ON[0] = v
    BATTERY_ON[1] = v
end

create_command(
    "FlyWithLua/AircraftCommands/Batteries_ON",
    "Batteries 1 + 2 ON",
    "batteries_set(1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/Batteries_OFF",
    "Batteries 1 + 2 OFF",
    "batteries_set(0)",
    "",
    ""
)

---------------------------------------------------------------------
-- REVERSER ENGINE 1
---------------------------------------------------------------------

create_command(
    "FlyWithLua/AircraftCommands/Reverser_1",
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
    "FlyWithLua/AircraftCommands/Reverser_2",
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
    "FlyWithLua/AircraftCommands/AirCon_toggle",
    "Air conditioning ON/OFF toggle",
    "aircon_toggle()",
    "",
    ""
)

---------------------------------------------------------------------
-- CREW OXYGEN TOGGLE
---------------------------------------------------------------------
-- Fallback for the native sim/oxy/crew_valve_toggle: reads the valve state
-- and fires crew_valve_on / crew_valve_off.
-- OXY_TOGGLE_USE_LUA = false: LP_Oxy_toggle uses the native toggle command
-- OXY_TOGGLE_USE_LUA = true : LP_Oxy_toggle uses oxy_toggle() below

OXY_TOGGLE_USE_LUA = false

function oxy_toggle()
    local on = get("sim/cockpit2/oxygen/actuators/o2_valve_on")
    if on ~= nil and on ~= 0 then
        command_once("sim/oxy/crew_valve_off")
    else
        command_once("sim/oxy/crew_valve_on")
    end
end

function oxy_toggle_lp()
    if OXY_TOGGLE_USE_LUA then
        oxy_toggle()
    else
        command_once("sim/oxy/crew_valve_toggle")
    end
end

create_command(
    "FlyWithLua/AircraftCommands/Oxy_toggle",
    "Crew oxygen ON/OFF toggle (Lua, via valve state)",
    "oxy_toggle()",
    "",
    ""
)

---------------------------------------------------------------------
-- FEATHER ENGINE 1 -- BE58 ONLY
---------------------------------------------------------------------

ENGN_PROP = dataref_table("sim/flightmodel/engine/ENGN_prop")

create_command(
    "FlyWithLua/AircraftCommands/Feather_1",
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
    "FlyWithLua/AircraftCommands/Feather_2",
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
    "FlyWithLua/AircraftCommands/SR22_Temp_up",
    "SR22: cabin temp control +0.1",
    "sr22_temp_step(1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Temp_down",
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
    "FlyWithLua/AircraftCommands/SR22_Alternate_Air_push",
    "SR22: alternate air push (closed, 0)",
    "sr22_alt_air_set(0)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Alternate_Air_pull",
    "SR22: alternate air pull (open, 1)",
    "sr22_alt_air_set(1)",
    "",
    ""
)

---------------------------------------------------------------------
-- ALTERNATE AIR TOGGLE -- SR22 ONLY
---------------------------------------------------------------------
-- Two steps: 1. toggle the static source (same X-Plane command as in the
-- B58), 2. shortly after, move the SR22 knob to match (0 / 1).
-- The static source decides the direction, so both always end up in sync.

SR22_ALT_AIR_DELAY  = 0.2     -- seconds between step 1 and step 2
SR22_ALT_AIR_TARGET = nil     -- pending knob position, nil = nothing pending
SR22_ALT_AIR_T      = 0

function sr22_alt_air_toggle()
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    if SR22_ALT_AIR_TARGET ~= nil then return end      -- still switching
    local ratio = get("sim/cockpit2/switches/alternate_static_air_ratio")
    if type(ratio) ~= "number" then return end
    SR22_ALT_AIR_TARGET = (ratio > 0.5) and 0 or 1
    SR22_ALT_AIR_T      = os.clock()
    command_once("sim/ice/alternate_static_port")
end

function sr22_alt_air_tick()
    if SR22_ALT_AIR_TARGET == nil then return end
    if os.clock() - SR22_ALT_AIR_T < SR22_ALT_AIR_DELAY then return end
    sr22_alt_air_set(SR22_ALT_AIR_TARGET)
    SR22_ALT_AIR_TARGET = nil
end

do_often("sr22_alt_air_tick()")

create_command(
    "FlyWithLua/AircraftCommands/SR22_Alternate_Air_toggle",
    "SR22: alternate air toggle (static source + knob)",
    "sr22_alt_air_toggle()",
    "",
    ""
)


---------------------------------------------------------------------
-- GENERIC LIGHTS ON / OFF -- BE58 AND SR22 ONLY
---------------------------------------------------------------------
-- generic_lights_switch: 0 = off, 1 = full intensity
-- BE58: index 0 = ice light
-- SR22: index 0 = pilot flood, 1 = copilot flood, 12 = ice light

GENERIC_LIGHTS = dataref_table("sim/cockpit2/switches/generic_lights_switch")

function generic_light_set(profile, index, v)
    if AIRCRAFT_PROFILE ~= profile then return end
    GENERIC_LIGHTS[index] = v
end

create_command(
    "FlyWithLua/AircraftCommands/B58_Ice_Light_ON",
    "B58: ice light ON",
    "generic_light_set('BE58', 0, 1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/B58_Ice_Light_OFF",
    "B58: ice light OFF",
    "generic_light_set('BE58', 0, 0)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Pilot_Flood_Light_ON",
    "SR22: pilot flood light ON",
    "generic_light_set('SR22', 0, 1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Pilot_Flood_Light_OFF",
    "SR22: pilot flood light OFF",
    "generic_light_set('SR22', 0, 0)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Copilot_Flood_Light_ON",
    "SR22: copilot flood light ON",
    "generic_light_set('SR22', 1, 1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Copilot_Flood_Light_OFF",
    "SR22: copilot flood light OFF",
    "generic_light_set('SR22', 1, 0)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Ice_Light_ON",
    "SR22: ice light ON",
    "generic_light_set('SR22', 12, 1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Ice_Light_OFF",
    "SR22: ice light OFF",
    "generic_light_set('SR22', 12, 0)",
    "",
    ""
)

---------------------------------------------------------------------
-- LIGHT DIMMER FOR ROTARY SWITCH -- SHARED HELPERS
---------------------------------------------------------------------
-- One rotary (brighter / darker, one step per tick) controls two lights:
--   select button not held = panel flood light
--   select button held     = instrument brightness
-- All range from 0 (off) to 1 (full). SR22 and B58 have their own commands.

DIM_STEP = 0.1

local function dim_next(v, dir)
    v = v + dir * DIM_STEP
    v = math.floor(v / DIM_STEP + 0.5) * DIM_STEP   -- avoid float drift
    return math.max(0, math.min(1, v))
end

local function dim_dataref(name, dir)
    local v = get(name)
    if type(v) ~= "number" then return end
    set(name, dim_next(v, dir))
end

---------------------------------------------------------------------
-- LIGHT DIMMER -- SR22 ONLY
---------------------------------------------------------------------
-- panel flood light = generic light index 6

SR22_DIM_SELECT = false     -- true while the select button is held

function sr22_dim(dir)
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    if SR22_DIM_SELECT then
        dim_dataref("sim/cockpit/electrical/instrument_brightness", dir)
    else
        GENERIC_LIGHTS[6] = dim_next(GENERIC_LIGHTS[6], dir)
    end
end

create_command(
    "FlyWithLua/AircraftCommands/SR22_Dimmer_up",
    "SR22: rotary brighter (panel flood / with select: instruments)",
    "sr22_dim(1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Dimmer_down",
    "SR22: rotary darker (panel flood / with select: instruments)",
    "sr22_dim(-1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_Dimmer_select_hold",
    "SR22: hold = rotary controls instrument brightness",
    "SR22_DIM_SELECT = true",
    "",
    "SR22_DIM_SELECT = false"
)

---------------------------------------------------------------------
-- LIGHT DIMMER -- BE58 ONLY
---------------------------------------------------------------------
-- instruments = flight, engine and sub panel together, each one step from
-- its own position

B58_DIM_SELECT = false      -- true while the select button is held

function b58_dim(dir)
    if AIRCRAFT_PROFILE ~= "BE58" then return end
    if B58_DIM_SELECT then
        dim_dataref("laminar/b58/lighting/flight_inst_rheo", dir)
        dim_dataref("laminar/b58/lighting/eng_inst_rheo", dir)
        dim_dataref("laminar/b58/lighting/sub_panel_rheo", dir)
    else
        dim_dataref("laminar/b58/lighting/inst_flood_rheo", dir)
    end
end

create_command(
    "FlyWithLua/AircraftCommands/B58_Dimmer_up",
    "B58: rotary brighter (panel flood / with select: instruments)",
    "b58_dim(1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/B58_Dimmer_down",
    "B58: rotary darker (panel flood / with select: instruments)",
    "b58_dim(-1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/B58_Dimmer_select_hold",
    "B58: hold = rotary controls instrument brightness",
    "B58_DIM_SELECT = true",
    "",
    "B58_DIM_SELECT = false"
)

---------------------------------------------------------------------
-- LONG-PRESS COMMANDS
---------------------------------------------------------------------
-- Short press (< LP_HOLD s): 'short' command fires on key release.
-- Long press (>= LP_HOLD s): 'long' command fires while still held;
--                            nothing more happens on release.
-- Empty string = no action for that press length.
-- Instead of a command name, a Lua function can be given (see BATTERIES).
-- short_profile / long_profile = "SR22" / "BE58": that half is only active
-- in that aircraft (aircraft-specific laminar command); the other half
-- stays available in every aircraft.

LP_HOLD = 1.0

---------------------------------------------------------------------
-- LONG-PRESS: ALL AIRCRAFT (standard X-Plane commands)
---------------------------------------------------------------------

LP_DEFS = {
    -- id                    short command                          long command
    TKS_PUMP         = { short = "sim/ice/tks_bkup_off",                 long = "sim/ice/tks_bkup_on",
                         name = "LP_TKS_Pump_OFF_MAN",       desc = "- Long: TKS backup pump MAN" },
    WINDOW_HEAT      = { short = "sim/ice/window_heat_off",              long = "sim/ice/window_heat_on",
                         name = "LP_Window_Heat_OFF_ON",      desc = "- Long: window heat ON" },
    BATTERIES        = { short = function() batteries_set(1) end,        long = function() batteries_set(0) end,
                         name = "LP_Batteries_toggle",          desc = "- Short: batteries 1 + 2 ON / Long: batteries 1 + 2 OFF" },
    GEN1             = { short = "sim/electrical/generator_1_on",        long = "sim/electrical/generator_1_off",
                         name = "LP_Generator_1_ON_OFF",      desc = "- Long: generator 1 OFF" },
    GEN2             = { short = "sim/electrical/generator_2_on",        long = "sim/electrical/generator_2_off",
                         name = "LP_Generator_2_ON_OFF",      desc = "- Long: generator 2 OFF" },
    AVIONICS         = { short = "sim/systems/avionics_on",              long = "sim/systems/avionics_off",
                         name = "LP_Avionics_ON_OFF",         desc = "- Long: avionics OFF" },
    COM1             = { short = "sim/audio_panel/monitor_audio_com1",   long = "sim/audio_panel/transmit_audio_com1",
                         name = "LP_COM1_monitor_transmit",   desc = "- Long: COM1 transmit" },
    COM2             = { short = "sim/audio_panel/monitor_audio_com2",   long = "sim/audio_panel/transmit_audio_com2",
                         name = "LP_COM2_monitor_transmit",   desc = "- Long: COM2 transmit" },
    NAV1_NAV2        = { short = "sim/audio_panel/monitor_audio_nav1",   long = "sim/audio_panel/monitor_audio_nav2",
                         name = "LP_NAV1_NAV2_monitor",       desc = "- Long: NAV2 monitor" },
    MKR              = { short = "",                                     long = "sim/audio_panel/monitor_audio_mkr",
                         name = "LP_MKR_toggle",              desc = "- Long: marker audio toggle" },
    ADF1_MKR         = { short = "sim/audio_panel/monitor_audio_adf1",   long = "sim/audio_panel/monitor_audio_mkr",
                         name = "LP_ADF1_monitor_MKR",        desc = "- Long: marker audio toggle" },
    OXY              = { short = "sim/oxy/crew_valve_on",                long = "sim/oxy/crew_valve_off",
                         name = "LP_Oxy_ON_OFF",              desc = "- Long: crew oxygen OFF" },
    -- native or Lua toggle, see OXY_TOGGLE_USE_LUA
    OXY_TOGGLE       = { short = "",                                     long = oxy_toggle_lp,
                         name = "LP_Oxy_toggle",              desc = "- Long: crew oxygen toggle" },
    PARACHUTE        = { short = "",                                     long = "sim/flight_controls/deploy_parachute",
                         name = "LP_Deploy_Parachute",          desc = "- Long: deploy parachute" },
    XCL_LIST         = { short = "bgood/xchecklist/next_checklist",      long = "bgood/xchecklist/prev_checklist",
                         name = "LP_XCL_next_prev_list",      desc = "- Long: Xchecklist previous checklist" },
    XCL_ITEM         = { short = "bgood/xchecklist/check_item",          long = "bgood/xchecklist/reload_checklist",
                         name = "LP_XCL_check_reload",        desc = "- Long: Xchecklist reload checklist" },
    -- C172: avionics bus 2 is switched via the cross tie
    CROSS_TIE        = { short = "sim/electrical/cross_tie_on",          long = "sim/electrical/cross_tie_off",
                         name = "LP_Cross_Tie_ON_OFF",        desc = "- Long: cross tie OFF (C172: avionics bus 2 OFF)" },
    -- single fuel selector (C172): ignition short, tank selector long
    IGN1_DN_TANK_L   = { short = "sim/ignition/ignition_down_1",         long = "sim/fuel/fuel_tank_selector_lft_one",
                         name = "LP_Ignition_1_DOWN_Tank_LEFT", desc = "- Long: fuel tank selector left" },
    IGN1_UP_TANK_R   = { short = "sim/ignition/ignition_up_1",           long = "sim/fuel/fuel_tank_selector_rgt_one",
                         name = "LP_Ignition_1_UP_Tank_RIGHT",  desc = "- Long: fuel tank selector right" },
}

---------------------------------------------------------------------
-- LONG-PRESS: BE58 ONLY (laminar/b58 commands)
---------------------------------------------------------------------
-- ignition (short) = all aircraft, fuel selector (long) = BE58 only.
-- Right selector commands are intentionally crossed (B58 REP: R_up turns
-- the right selector the same way as L_dwn) - same as the old SHIFT mapping.

LP_DEFS.B58_IGN1_DN_FUEL_L_DN = { short = "sim/ignition/ignition_down_1", long = "laminar/b58/fuel_selector_L_dwn",
                                  long_profile = "BE58",
                                  name = "LP_Ignition_1_DOWN_Fuel_L_DOWN", desc = "- Long: left fuel selector down (B58)" }
LP_DEFS.B58_IGN1_UP_FUEL_L_UP = { short = "sim/ignition/ignition_up_1",   long = "laminar/b58/fuel_selector_L_up",
                                  long_profile = "BE58",
                                  name = "LP_Ignition_1_UP_Fuel_L_UP",     desc = "- Long: left fuel selector up (B58)" }
LP_DEFS.B58_IGN2_DN_FUEL_R_DN = { short = "sim/ignition/ignition_down_2", long = "laminar/b58/fuel_selector_R_up",
                                  long_profile = "BE58",
                                  name = "LP_Ignition_2_DOWN_Fuel_R_DOWN", desc = "- Long: right fuel selector down (B58)" }
LP_DEFS.B58_IGN2_UP_FUEL_R_UP = { short = "sim/ignition/ignition_up_2",   long = "laminar/b58/fuel_selector_R_dwn",
                                  long_profile = "BE58",
                                  name = "LP_Ignition_2_UP_Fuel_R_UP",     desc = "- Long: right fuel selector up (B58)" }

                                  
---------------------------------------------------------------------
-- LONG-PRESS: SR22 ONLY (laminar/sr22 commands)
---------------------------------------------------------------------

LP_DEFS.TKS_OFF_ON    = { short = "laminar/sr22/switch/ice_protect_off",  long = "laminar/sr22/switch/ice_protect_on",
                          short_profile = "SR22", long_profile = "SR22",
                          name = "LP_TKS_OFF_ON",      desc = "- Long: TKS ON (SR22)" }
LP_DEFS.TKS_NORM_HIGH = { short = "laminar/sr22/switch/ice_protect_norm", long = "laminar/sr22/switch/ice_protect_high",
                          short_profile = "SR22", long_profile = "SR22",
                          name = "LP_TKS_NORM_HIGH",   desc = "- Long: TKS HIGH (SR22)" }
-- ignition (short) = all aircraft, fuel selector (long) = SR22 only
LP_DEFS.IGN_DN_FUEL_L = { short = "sim/ignition/ignition_down_1",         long = "laminar/sr22/fuel_sel_left_select",
                          long_profile = "SR22",
                          name = "LP_Ignition_DOWN_Fuel_Sel_LEFT", desc = "- Long: fuel selector left (SR22)" }
LP_DEFS.IGN_UP_FUEL_R = { short = "sim/ignition/ignition_up_1",           long = "laminar/sr22/fuel_sel_right_select",
                          long_profile = "SR22",
                          name = "LP_Ignition_UP_Fuel_Sel_RIGHT",  desc = "- Long: fuel selector right (SR22)" }
LP_DEFS.FAN_UP_DOWN   = { short = "laminar/sr22/fan_speed_right",         long = "laminar/sr22/fan_speed_left",
                          short_profile = "SR22", long_profile = "SR22",
                          name = "LP_Fan_UP_DOWN",     desc = "- Long: fan speed down (SR22)" }



---------------------------------------------------------------------
-- LONG-PRESS: HANDLERS
---------------------------------------------------------------------

LP_PRESS_T = {}
LP_FIRED   = {}

-- fire the short or long half of a definition, respecting its profile
local function lp_fire(def, half)
    local cmd  = def[half]
    local prof = def[half .. "_profile"]
    if cmd == nil or cmd == "" then return end
    if prof ~= nil and prof ~= AIRCRAFT_PROFILE then return end
    if type(cmd) == "function" then
        cmd()
    else
        command_once(cmd)
    end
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
        lp_fire(def, "long")
    end
end

function lp_end(id)
    local def = LP_DEFS[id]
    if def and LP_PRESS_T[id] and not LP_FIRED[id] then
        if os.clock() - LP_PRESS_T[id] >= LP_HOLD then
            -- held long enough but no hold callback in between: treat as long
            lp_fire(def, "long")
        else
            lp_fire(def, "short")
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
