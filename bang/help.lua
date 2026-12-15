-- This file is part of bang.
--
-- bang is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- bang is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- Software freedom is inseparable from freedom of thought. Fascism -
-- in all its forms - is incompatible with the values this project stands
-- on, even though the GPL itself cannot and does not restrict who may
-- use this software. See FREEDOM.md.
--
-- You should have received a copy of the GNU General Public License
-- along with bang.  If not, see <https://www.gnu.org/licenses/>.
--
-- For further information about bang you can visit
-- https://codeberg.org/cdsoft/luax

local F = require "F"

local product_name = ""
local description = {}
local epilog = {}
local targets = {}

local help = {}
local mt = {__index={}}

local function i(s)
    return s : gsub("%$name", product_name)
end

function help.name(txt)
    product_name = txt
end

function help.description(txt)
    description[#description+1] = i(txt:rtrim())
end

function help.epilog(txt)
    epilog[#epilog+1] = i(txt:rtrim())
end

help.epilogue = help.epilog

function help.target(name)
    return function(txt)
        targets[#targets+1] = {name=name, txt=i(txt)}
    end
end

function mt.__call(_, ...)
    return help.target(...)
end

local function help_defined()
    return not F.null(description) or not F.null(epilog) or not F.null(targets)
end

function mt.__index:default_target_needed()
    return help_defined()
end

function mt.__index:gen(help_token)
    if not help_defined() then return end

    if not F.null(targets) then
        table.insert(targets, 1, {name="help", txt="show this help message"})
    end

    local w = F(targets):map(function(t) return #t.name end):maximum()
    local function justify(s)
        return s..(" "):rep(w-#s)
    end

    section "Help"

    local help_message = F{
        F.null(description) and {} or F.unlines(description),
        "",
        F.null(targets) and {} or {
            "Targets:",
            F.map(targets, function(target)
                return ("  %s   %s"):format(justify(target.name), target.txt)
            end)
        },
        "",
        F.null(epilog) and {} or F.unlines(epilog),
    } : flatten()
      : unlines()
      : trim()
      : gsub("\n\n+", "\n\n")   -- remove duplicate blank lines
      : lines()

    acc(help_token) {
        F.unlines(F.map(help_message, F.compose{string.rtrim, F.prefix"# "})),
        "\n",
    }

    build "help" {
        ["$no_default"] = true,
        description = "help",
        command = F(help_message)
          : map(function(line) return ("echo %q"):format(line) end)
          : str "; $\n            "
    }

end

return setmetatable(help, mt)
