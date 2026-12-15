--[[
This file is part of luax.

luax is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

luax is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

Software freedom is inseparable from freedom of thought. Fascism -
in all its forms - is incompatible with the values this project stands
on, even though the GPL itself cannot and does not restrict who may
use this software. See FREEDOM.md.

You should have received a copy of the GNU General Public License
along with luax.  If not, see <https://www.gnu.org/licenses/>.

For further information about luax you can visit
https://codeberg.org/cdsoft/luax
--]]

local F = require "F"
local fs = require "fs"
local sh = require "sh"
local sys = require "sys"

local has = {}

-------------------------------------------------------------------------------
-- Pandoc detection
-------------------------------------------------------------------------------

local minimal_pandoc_version = {3, 1, 12, 3}
local pandoc_version = F.map((sh"pandoc --version 2>/dev/null" or "0") : match"[%d%.]+" : split"%.", tonumber)

has.pandoc = F.op.uge(pandoc_version, minimal_pandoc_version)

-------------------------------------------------------------------------------
-- Figure detection
-------------------------------------------------------------------------------

has.figure = fs.findpath "fig" ~= nil

-------------------------------------------------------------------------------
-- Req detection
-------------------------------------------------------------------------------

has.req = fs.findpath "req" ~= nil

-------------------------------------------------------------------------------
-- 32-bit support detection
-------------------------------------------------------------------------------

local test32 = vars%"$cache/test32" -- installed by [ref:test32]

has.x86_support =
    sys.os == "linux" and sys.arch == "x86_64" and
    sh.run { test32, "2>/dev/null" } == true

-------------------------------------------------------------------------------
-- Return the feature table
-------------------------------------------------------------------------------

return has
