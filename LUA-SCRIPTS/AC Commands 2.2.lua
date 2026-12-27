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
-- 2.2: removed unused commands: Batteries_ON / _OFF, Oxy_toggle,
--      LP_Oxy_toggle, SR22_Alternate_Air_push / _pull (SR22_Alternate_Air_toggle
--      stays), LP_Ignition_1/2_..._Fuel_L/R_... (B58),
--      LP_Ignition_..._Fuel_Sel_LEFT / _RIGHT (SR22), LP_Fan_UP_DOWN,
--      LP_Ignition_1_DOWN_Tank_LEFT / LP_Ignition_1_UP_Tank_RIGHT.
--      Added: LP_Autopilot_FD_toggle (short = autopilot, long = flight director).
--      LP_Oxy_ON_OFF: long press = crew oxygen toggle, short press = no action
--      (function of the removed LP_Oxy_toggle; command name unchanged).
--      Removed: LP_NAV1_NAV2_monitor, LP_MKR_toggle, LP_ADF1_monitor_MKR
--      (now Shift + native command in the key profiles).
--      Removed: LP_TKS_OFF_ON, LP_TKS_NORM_HIGH, LP_TKS_Pump_OFF_MAN,
--      LP_Window_Heat_OFF_ON. Replaced by SR22_TKS_toggle,
--      SR22_TKS_Norm_High_toggle, TKS_Pump_toggle, Window_Heat_toggle.
--      Added: XPDR_OFF / _STBY / _ON / _ALT / _IDENT for a rotary switch
--      (all aircraft; PA-18 and Stinson L-5 turn the cockpit knob stepwise).
--      Added: Fuel_Sel_UP / _DOWN / _OFF (C172, PA-18, Stinson L-5).
--      Added: C172_Dimmer_up / _down / _select_hold and
--      C172_Pilot_ / C172_Copilot_Flood_Light_ON / _OFF
--      (these also work in the PA-18 and Stinson L-5).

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
    elseif icao == "PA18" then
        AIRCRAFT_PROFILE = "PA18"
    elseif icao == "L5" then
        AIRCRAFT_PROFILE = "L5"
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
-- BATTERIES -- ALL AIRCRAFT (used by LP_Batteries_toggle)
---------------------------------------------------------------------
-- battery_on: index 0 = battery 1, index 1 = battery 2; 1 = on, 0 = off

BATTERY_ON = dataref_table("sim/cockpit2/electrical/battery_on")

function batteries_set(v)
    BATTERY_ON[0] = v
    BATTERY_ON[1] = v
end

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
-- TRANSPONDER ROTARY SWITCH -- ALL AIRCRAFT
---------------------------------------------------------------------
-- One command per switch position: OFF, STBY, ON, ALT, IDENT.
-- Default: the native X-Plane command is passed on.
-- PA-18 and Stinson L-5: the native mode commands do not move the cockpit
-- knob. There the knob is turned with transponder_up / _dn (same commands
-- as a mouse click) until it shows the selected position.
-- PA-18: the knob has its own read-only dataref (Laminar xlua script).
-- L-5:   the knob shows the real mode; if up / dn do not lead to the
--        selected position, the mode is written directly.

XPDR_MODE_REF  = "sim/cockpit2/radios/actuators/transponder_mode"
XPDR_STEP_TIME = 0.15      -- seconds between two knob steps
XPDR_MAX_STEPS = 8         -- safety limit per switch movement

-- mode values: 0 = off, 1 = standby, 2 = on, 3 = alt
XPDR_NATIVE = {
    [0] = "sim/transponder/transponder_off",
    [1] = "sim/transponder/transponder_standby",
    [2] = "sim/transponder/transponder_on",
    [3] = "sim/transponder/transponder_alt",
}

XPDR_KNOBS = {
    PA18 = { ref = "laminar/pa18/transponder/mode", direct_write = false },
    L5   = { ref = XPDR_MODE_REF,                   direct_write = true  },
}

XPDR_TARGET    = nil       -- selected mode, nil = nothing to do
XPDR_IDENT     = false     -- send ident when the target is reached
XPDR_STEPS     = 0
XPDR_LAST_POS  = nil       -- knob position before the last step
XPDR_LAST_DIR  = 0         -- direction of the last step
XPDR_WRITTEN   = false     -- direct write already tried
XPDR_NEXT_TIME = 0

function xpdr_select(mode, ident)
    if XPDR_KNOBS[AIRCRAFT_PROFILE] == nil then
        XPDR_TARGET = nil
        if ident then
            command_once("sim/transponder/transponder_ident")
        else
            command_once(XPDR_NATIVE[mode])
        end
        return
    end
    -- a running movement simply gets the new target
    XPDR_TARGET   = mode
    XPDR_IDENT    = ident
    XPDR_STEPS    = 0
    XPDR_LAST_POS = nil
    XPDR_LAST_DIR = 0
    XPDR_WRITTEN  = false
end

function xpdr_tick()
    if XPDR_TARGET == nil then return end

    local knob = XPDR_KNOBS[AIRCRAFT_PROFILE]
    if knob == nil then            -- aircraft changed in the meantime
        XPDR_TARGET = nil
        return
    end

    local now = os.clock()
    if now < XPDR_NEXT_TIME then return end
    XPDR_NEXT_TIME = now + XPDR_STEP_TIME

    local pos = get(knob.ref)
    if type(pos) ~= "number" then
        logMsg("AC Commands: transponder knob not readable: " .. knob.ref)
        command_once(XPDR_NATIVE[XPDR_TARGET])
        XPDR_TARGET = nil
        return
    end
    pos = math.floor(pos + 0.5)

    -- target reached
    if pos == XPDR_TARGET then
        -- PA-18: knob is right, but the real mode may still differ
        if get(XPDR_MODE_REF) ~= XPDR_TARGET then
            command_once(XPDR_NATIVE[XPDR_TARGET])
        end
        if XPDR_IDENT then
            command_once("sim/transponder/transponder_ident")
        end
        XPDR_TARGET = nil
        return
    end

    -- stuck (no change), stepped past the target, or too many steps
    local dir = (pos < XPDR_TARGET) and 1 or -1
    local failed = pos == XPDR_LAST_POS
        or (XPDR_LAST_DIR ~= 0 and dir ~= XPDR_LAST_DIR)
        or XPDR_STEPS >= XPDR_MAX_STEPS

    if failed then
        if knob.direct_write and not XPDR_WRITTEN then
            XPDR_WRITTEN = true
            set(knob.ref, XPDR_TARGET)
        else
            logMsg("AC Commands: transponder knob stays at " .. pos ..
                   ", selected " .. XPDR_TARGET)
            XPDR_TARGET = nil
        end
        return
    end

    XPDR_LAST_POS = pos
    XPDR_LAST_DIR = dir
    XPDR_STEPS    = XPDR_STEPS + 1
    if dir > 0 then
        command_once("sim/transponder/transponder_up")
    else
        command_once("sim/transponder/transponder_dn")
    end
end

do_every_frame("xpdr_tick()")

create_command(
    "FlyWithLua/AircraftCommands/XPDR_OFF",
    "Transponder switch: OFF",
    "xpdr_select(0, false)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/XPDR_STBY",
    "Transponder switch: STANDBY",
    "xpdr_select(1, false)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/XPDR_ON",
    "Transponder switch: ON",
    "xpdr_select(2, false)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/XPDR_ALT",
    "Transponder switch: ALT",
    "xpdr_select(3, false)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/XPDR_IDENT",
    "Transponder switch: IDENT (PA-18, L-5: knob to ALT first)",
    "xpdr_select(3, true)",
    "",
    ""
)

---------------------------------------------------------------------
-- FUEL SELECTOR UP / DOWN / OFF -- C172, PA-18, STINSON L-5
---------------------------------------------------------------------
-- Each of these aircraft has its own selector commands; only those of the
-- loaded aircraft are fired.
-- UP:   left -> (both) -> right, stops at right
-- DOWN: right -> (both) -> left, stops at left
-- OFF:  PA-18 and L-5: turns the handle to OFF step by step (the native
--       command would close the tank without moving the handle);
--       all other aircraft: native command.
-- From OFF, UP goes to left and DOWN to right (PA-18, L-5).

FUEL_SEL_REF       = "sim/cockpit2/fuel/fuel_tank_selector"
FUEL_SEL_NONE      = "sim/fuel/fuel_selector_none"
FUEL_SEL_STEP_TIME = 0.35  -- seconds between two steps (handle animation)
FUEL_SEL_MAX_STEPS = 4     -- safety limit for OFF

-- selector values: 0 = off, 1 = left, 3 = right, 4 = both
FUEL_SEL_CMDS = {
    C172 = { up = "laminar/c172/fuel_selector_up", down = "laminar/c172/fuel_selector_dwn", step_off = false },
    PA18 = { up = "laminar/pa18/fuel_selector_up", down = "laminar/pa18/fuel_selector_dwn", step_off = true  },
    L5   = { up = "laminar/L5/fuel_selector_up",   down = "laminar/L5/fuel_selector_dwn",   step_off = true  },
}

FUEL_SEL_OFF_ACTIVE = false
FUEL_SEL_STEPS      = 0
FUEL_SEL_NEXT_TIME  = 0

function fuel_sel_step(half)
    FUEL_SEL_OFF_ACTIVE = false    -- UP / DOWN cancels a running OFF
    local sel = FUEL_SEL_CMDS[AIRCRAFT_PROFILE]
    if sel == nil then return end
    local pos = get(FUEL_SEL_REF)
    if half == "up"   and pos == 3 then return end
    if half == "down" and pos == 1 then return end
    command_once(sel[half])
end

function fuel_sel_off()
    local sel = FUEL_SEL_CMDS[AIRCRAFT_PROFILE]
    if sel == nil or not sel.step_off then
        command_once(FUEL_SEL_NONE)
        return
    end
    FUEL_SEL_OFF_ACTIVE = true
    FUEL_SEL_STEPS      = 0
end

function fuel_sel_tick()
    if not FUEL_SEL_OFF_ACTIVE then return end

    local sel = FUEL_SEL_CMDS[AIRCRAFT_PROFILE]
    if sel == nil or not sel.step_off then     -- aircraft changed
        FUEL_SEL_OFF_ACTIVE = false
        return
    end

    local now = os.clock()
    if now < FUEL_SEL_NEXT_TIME then return end
    FUEL_SEL_NEXT_TIME = now + FUEL_SEL_STEP_TIME

    local pos = get(FUEL_SEL_REF)
    if pos == 0 then
        FUEL_SEL_OFF_ACTIVE = false
        return
    end

    if FUEL_SEL_STEPS >= FUEL_SEL_MAX_STEPS then
        logMsg("AC Commands: fuel selector stays at " .. tostring(pos) ..
               ", closing the tank with the native command")
        command_once(FUEL_SEL_NONE)
        FUEL_SEL_OFF_ACTIVE = false
        return
    end

    -- shortest way: right -> off is one step up, left -> off one step down
    FUEL_SEL_STEPS = FUEL_SEL_STEPS + 1
    command_once(pos == 3 and sel.up or sel.down)
end

do_every_frame("fuel_sel_tick()")

create_command(
    "FlyWithLua/AircraftCommands/Fuel_Sel_UP",
    "Fuel selector towards RIGHT (C172, PA-18, L-5)",
    "fuel_sel_step('up')",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/Fuel_Sel_DOWN",
    "Fuel selector towards LEFT (C172, PA-18, L-5)",
    "fuel_sel_step('down')",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/Fuel_Sel_OFF",
    "Fuel selector OFF",
    "fuel_sel_off()",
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
-- ALTERNATE AIR SET -- SR22 ONLY (used by the toggle below)
---------------------------------------------------------------------
-- laminar/sr22/alt_air_pull: slider, 0 = fully closed, 1 = fully open

function sr22_alt_air_set(v)
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    set("laminar/sr22/alt_air_pull", v)
end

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
-- All range from 0 (off) to 1 (full). SR22, B58 and C172 have their own
-- commands (C172: glareshield instead of panel flood light).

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
-- LIGHT DIMMER AND FLOOD LIGHTS -- C172, PA-18, STINSON L-5
---------------------------------------------------------------------
-- The C172_ command names are also used in the PA-18 and L-5 (same profile).
-- PA-18: panel 0 = panel lamp (its only lamp), instrument 0 = instruments
-- L-5:   panel 1 = front lamp, 2 = rear lamp, instrument 0 = instruments;
--        the lamp switches only know on (0.2) / off and do not follow the
--        rotary
-- C172:
-- panel_brightness_ratio:      0 = pilot flood, 1 = copilot flood,
--                              3 = glareshield
-- instrument_brightness_ratio: 0 = panel, 1 = radios, 2 = pedestal
-- with select: panel, radios and pedestal together, each one step from its
-- own position
-- G1000 version: Laminar ties the glareshield to the panel brightness, so
-- the rotary has no effect there without select.

C172_PANEL_LIGHTS = dataref_table("sim/cockpit2/switches/panel_brightness_ratio")
C172_INST_LIGHTS  = dataref_table("sim/cockpit2/switches/instrument_brightness_ratio")

C172_DIM_SELECT = false     -- true while the select button is held

-- panel = panel_brightness_ratio index for the rotary without select
-- inst  = instrument_brightness_ratio indices for the rotary with select
C172_DIM_CHANNELS = {
    C172 = { panel = 3, inst = { 0, 1, 2 } },
    PA18 = { panel = 0, inst = { 0 } },
    L5   = { panel = 1, inst = { 0 } },
}

function c172_dim(dir)
    local ch = C172_DIM_CHANNELS[AIRCRAFT_PROFILE]
    if ch == nil then return end
    if C172_DIM_SELECT then
        for _, i in ipairs(ch.inst) do
            C172_INST_LIGHTS[i] = dim_next(C172_INST_LIGHTS[i], dir)
        end
    else
        C172_PANEL_LIGHTS[ch.panel] = dim_next(C172_PANEL_LIGHTS[ch.panel], dir)
    end
end

-- index: 0 = pilot, 1 = copilot; v: 1 = on, 0 = off
function c172_flood_set(index, v)
    if AIRCRAFT_PROFILE == "C172" then
        C172_PANEL_LIGHTS[index] = v
    elseif AIRCRAFT_PROFILE == "PA18" then
        if index == 0 then C172_PANEL_LIGHTS[0] = v end    -- only one lamp
    elseif AIRCRAFT_PROFILE == "L5" then
        -- Laminar commands: they also move the cockpit switch
        local lamp = (index == 0) and "panel_light" or "panel_light_rear"
        command_once("laminar/L5/" .. lamp .. ((v == 1) and "_on" or "_off"))
    end
end

create_command(
    "FlyWithLua/AircraftCommands/C172_Dimmer_up",
    "C172: rotary brighter (glareshield / with select: panel, radios, pedestal)",
    "c172_dim(1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/C172_Dimmer_down",
    "C172: rotary darker (glareshield / with select: panel, radios, pedestal)",
    "c172_dim(-1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/C172_Dimmer_select_hold",
    "C172: hold = rotary controls panel, radio and pedestal brightness",
    "C172_DIM_SELECT = true",
    "",
    "C172_DIM_SELECT = false"
)

create_command(
    "FlyWithLua/AircraftCommands/C172_Pilot_Flood_Light_ON",
    "C172: pilot flood light ON",
    "c172_flood_set(0, 1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/C172_Pilot_Flood_Light_OFF",
    "C172: pilot flood light OFF",
    "c172_flood_set(0, 0)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/C172_Copilot_Flood_Light_ON",
    "C172: copilot flood light ON",
    "c172_flood_set(1, 1)",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/C172_Copilot_Flood_Light_OFF",
    "C172: copilot flood light OFF",
    "c172_flood_set(1, 0)",
    "",
    ""
)

---------------------------------------------------------------------
-- ICE PROTECTION TOGGLES
---------------------------------------------------------------------
-- Read the switch state, then fire the matching ON or OFF command.
-- State not readable = nothing happens.

function ice_toggle(state, cmd_off, cmd_on)
    local v = get(state)
    if type(v) ~= "number" then return end
    if v ~= 0 then
        command_once(cmd_off)
    else
        command_once(cmd_on)
    end
end

-- SR22 only: TKS OFF / ON
function sr22_tks_toggle()
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    ice_toggle("laminar/sr22/switch/ice_protect",
               "laminar/sr22/switch/ice_protect_off",
               "laminar/sr22/switch/ice_protect_on")
end

-- SR22 only: TKS NORM / HIGH
function sr22_tks_norm_high_toggle()
    if AIRCRAFT_PROFILE ~= "SR22" then return end
    ice_toggle("laminar/sr22/switch/ice_norm_high",
               "laminar/sr22/switch/ice_protect_norm",
               "laminar/sr22/switch/ice_protect_high")
end

-- all aircraft: TKS backup pump OFF / MAN
function tks_pump_toggle()
    ice_toggle("sim/cockpit2/ice/tks_backup_pump",
               "sim/ice/tks_bkup_off",
               "sim/ice/tks_bkup_on")
end

-- all aircraft: window heat OFF / ON
function window_heat_toggle()
    ice_toggle("sim/cockpit2/ice/ice_window_heat_on",
               "sim/ice/window_heat_off",
               "sim/ice/window_heat_on")
end

create_command(
    "FlyWithLua/AircraftCommands/SR22_TKS_toggle",
    "SR22: TKS ON/OFF toggle",
    "sr22_tks_toggle()",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/SR22_TKS_Norm_High_toggle",
    "SR22: TKS NORM/HIGH toggle",
    "sr22_tks_norm_high_toggle()",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/TKS_Pump_toggle",
    "TKS backup pump OFF/MAN toggle",
    "tks_pump_toggle()",
    "",
    ""
)

create_command(
    "FlyWithLua/AircraftCommands/Window_Heat_toggle",
    "Window heat ON/OFF toggle",
    "window_heat_toggle()",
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
    AP_FD            = { short = "sim/autopilot/servos_toggle",          long = "sim/autopilot/fdir_toggle",
                         name = "LP_Autopilot_FD_toggle",     desc = "- Short: autopilot toggle / Long: flight director toggle" },
    OXY              = { short = "",                                     long = "sim/oxy/crew_valve_toggle",
                         name = "LP_Oxy_ON_OFF",              desc = "- Long: crew oxygen toggle" },
    PARACHUTE        = { short = "",                                     long = "sim/flight_controls/deploy_parachute",
                         name = "LP_Deploy_Parachute",          desc = "- Long: deploy parachute" },
    XCL_LIST         = { short = "bgood/xchecklist/next_checklist",      long = "bgood/xchecklist/prev_checklist",
                         name = "LP_XCL_next_prev_list",      desc = "- Long: Xchecklist previous checklist" },
    XCL_ITEM         = { short = "bgood/xchecklist/check_item",          long = "bgood/xchecklist/reload_checklist",
                         name = "LP_XCL_check_reload",        desc = "- Long: Xchecklist reload checklist" },
    -- C172: avionics bus 2 is switched via the cross tie
    CROSS_TIE        = { short = "sim/electrical/cross_tie_on",          long = "sim/electrical/cross_tie_off",
                         name = "LP_Cross_Tie_ON_OFF",        desc = "- Long: cross tie OFF (C172: avionics bus 2 OFF)" },
}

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
