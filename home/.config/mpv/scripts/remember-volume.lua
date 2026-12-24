-- remember-volume.lua -- reopen files at the volume you last left mpv at.
--
-- mpv's volume is a per-run software gain that resets to 100 (unity gain) on
-- every launch. This stores it in ~~state/volume on change and restores it at
-- startup. An explicit --volume= on the command line always wins.
--
-- Options (script-opts/remember_volume.conf):
--   default_volume=50   volume used on the very first run / unreadable state
--   min_interval=3      seconds to wait after the last change before writing

local mp = require "mp"
local msg = require "mp.msg"
local utils = require "mp.utils"
local options = require "mp.options"

local o = {
    default_volume = 50,
    min_interval = 3,
}
options.read_options(o, "remember_volume")

local state_dir = mp.command_native({"expand-path", "~~state/"})
local state_file = utils.join_path(state_dir, "volume")

local pending, timer

local function read_saved()
    local f = io.open(state_file, "r")
    if not f then return nil end
    local v = tonumber(f:read("*l"))
    f:close()
    return v
end

local function write_saved(v)
    local f = io.open(state_file, "w")
    if not f then
        -- first run and the state dir doesn't exist yet
        os.execute(string.format("mkdir -p %q", state_dir))
        f = io.open(state_file, "w")
    end
    if not f then
        msg.warn("cannot write " .. state_file)
        return
    end
    f:write(string.format("%g\n", v))
    f:close()
end

local function flush()
    if timer then timer:kill() end
    if pending == nil then return end
    write_saved(pending)
    pending = nil
end

local function restore()
    if mp.get_property_native("option-info/volume/set-from-commandline") then
        msg.verbose("--volume given on the command line, not restoring")
        return
    end
    local v = read_saved() or o.default_volume
    local max = mp.get_property_number("volume-max", 130)
    v = math.max(0, math.min(v, max))
    mp.set_property_number("volume", v)
    msg.verbose("restored volume " .. v)
end

restore()

mp.observe_property("volume", "number", function(_, v)
    if v == nil then return end
    pending = v
    if timer then timer:kill() end
    timer = mp.add_timeout(o.min_interval, flush)
end)

mp.register_event("shutdown", flush)
