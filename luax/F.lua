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

-- Load F.lua to add new methods to strings
--@LOAD=_

--[[------------------------------------------------------------------------@@@
# Functional programming utilities

```lua
local F = require "F"
```

`F` provides some useful functions inspired by functional programming languages,
especially by these Haskell modules:

- [`Data.List`](https://hackage.haskell.org/package/base-4.17.0.0/docs/Data-List.html)
- [`Data.Map`](https://hackage.haskell.org/package/containers-0.6.6/docs/Data-Map.html)
- [`Data.String`](https://hackage.haskell.org/package/base-4.17.0.0/docs/Data-String.html)
- [`Prelude`](https://hackage.haskell.org/package/base-4.17.0.0/docs/Prelude.html)

@@@]]

--[[@@@
This module provides functions for Lua tables that can represent both arrays (i.e. integral indices)
and tables (i.e. any indice types).
The `F` constructor adds methods to tables which may interfere with table fields that could have the same names.

@@@]]

require "luax-compat"

local getmetatable, setmetatable = getmetatable, setmetatable
local ipairs, pairs, next = ipairs, pairs, next
local load = load
local pcall = pcall
local rawequal, rawset = rawequal, rawset
local select = select
local tostring = tostring
local type = type

local t_create = table.create
local t_concat = table.concat
local t_insert, t_remove, t_move = table.insert, table.remove, table.move
local t_sort = table.sort
local t_pack, t_unpack = table.pack, table.unpack

local function t_create_safe(nseq)
    if nseq <= 0 then return {} end
    return t_create(nseq)
end

local s_byte, s_char = string.byte, string.char
local s_find, s_match, s_gmatch, s_gsub = string.find, string.match, string.gmatch, string.gsub
local s_format = string.format
local s_lower, s_upper = string.lower, string.upper
local s_rep = string.rep
local s_sub = string.sub

local s_bytes, s_chars
local s_cap
local s_take, s_drop
local s_head, s_tail
local s_init, s_last
local s_split

local abs = math.abs
local ceil = math.ceil
local fmod = math.fmod
local math_type = math.type
local max = math.max

local mathx = require "mathx"
local copysign = mathx.copysign
local isnormal = mathx.isnormal

local F = {}

local F_clone
local F_concat, F_merge
local F_pairs
local F_keys
local F_head, F_tail
local F_init, F_last
local F_take, F_drop
local F_take_while, F_drop_while, F_drop_while_end
local Nil
local F_comp, F_op_eq, F_op_lt
local F_quot_rem, F_div_mod
local F_is_prefix_of, F_is_suffix_of, F_is_infix_of
local F_const
local F_length
local F_null
local F_map, F_from_set
local F_foreach
local F_filterk
local F_flatten
local F_zip
local F_minimum
local F_permutations
local F_sum

--[[------------------------------------------------------------------------@@@
## Wrappers and helper functions

Previous versions of LuaX used metatables to add F metamethods to tables.
This was error prone when tables had keys overriding F method names.

From LuaX 12, all F functions are simple Lua functions that work on plain Lua tables.

To keep similar chaining features it introduces some wrappers on top of Lua table.

@@@]]

--[[------------------------------------------------------------------------@@@
### Function pipelines
@@@]]

--[[@@@
```lua
F.pipe(x} {
    { f1, a11, a12, ... },
    { f2, a21, a22, ... },
    ...
    { fn, an1, an2, ... },
}
```
> Calls functions `f1` to `fn` starting with the value of `x`.
> It returns `fn(...f2(f1(x, a11, a12, ...), a21, a22, ...), an1, an2, ...)`.
@@@]]

function F.pipe(x0)
    return function(steps)
        local x = x0
        for _, step in ipairs(steps) do
            assert(type(step) == "table", "Pipe steps must be a table with functions and arguments")
            x = step[1](x, t_unpack(step, 2, #step))
        end
        return x
    end
end

--[[------------------------------------------------------------------------@@@
### Table wrappers
@@@]]

--[[@@@
```lua
F(t) : method(...) : method(...) : unwrap()
```
> Wrap `t` in an object which metatable that can call and chain F functions.
> The `unwrap` method returns the wrapped table.
> The value is kept wrapped while it is a table. Other types or multiple values are automatically unwrapped.
@@@]]

local wrap
local wrapper_mt = {
    __index = function(_, name)
        local method = F[name]
        if method == nil then error(name..": unknown F method") end
        return function(self, ...)
            local vals = t_pack(method(self.wrapped, ...))
            if vals.n > 1 then return t_unpack(vals) end
            local val = vals[1]
            return type(val) == "table" and wrap(val) or val
        end
    end;
}
local unwrap = function(self) return self.wrapped end

wrap = function(t)
    local wrapper = {
        wrapped = t;
        unwrap = unwrap;
    }
    return setmetatable(wrapper, wrapper_mt)
end

--[[------------------------------------------------------------------------@@@
## Standard types, and related functions
@@@]]

local type_rank = {
    ["nil"]         = 0,
    ["number"]      = 1,
    ["string"]      = 2,
    ["boolean"]     = 3,
    ["table"]       = 4,
    ["function"]    = 5,
    ["thread"]      = 6,
    ["userdata"]    = 7,
}

local function universal_eq(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return false end
    if ta == "nil" then return true end
    if ta == "table" then
        local ks = F_keys(F_merge{a, b})
        for i = 1, #ks do
            local k = ks[i]
            if not universal_eq(a[k], b[k]) then return false end
        end
        return true
    end
    return a == b
end

local function universal_ne(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return true end
    if ta == "nil" then return false end
    if ta == "table" then
        local ks = F_keys(F_merge{a, b})
        for i = 1, #ks do
            local k = ks[i]
            if universal_ne(a[k], b[k]) then return true end
        end
        return false
    end
    return a ~= b
end

local function universal_comp(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return F_comp(type_rank[ta], type_rank[tb]) end
    if ta == "nil" then return 0 end
    if ta == "number" or ta == "string" or ta == "boolean" then return F_comp(a, b) end
    if ta == "table" then
        local ks = F_keys(F_merge{a, b})
        for i = 1, #ks do
            local k = ks[i]
            local ak = a[k]
            local bk = b[k]
            local order = universal_comp(ak, bk)
            if order ~= 0 then return order end
        end
        return 0
    end
    return F_comp(tostring(a), tostring(b))
end

local function universal_lt(a, b)
    return universal_comp(a, b) < 0
end

local function universal_le(a, b)
    return universal_comp(a, b) <= 0
end

local function universal_gt(a, b)
    return universal_comp(a, b) > 0
end

local function universal_ge(a, b)
    return universal_comp(a, b) >= 0
end

local function key_eq(a, b)
    return a == b
end

local function key_ne(a, b)
    return a ~= b
end

local function key_lt(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return type_rank[ta] < type_rank[tb] end
    return a < b
end

local function key_le(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return type_rank[ta] <= type_rank[tb] end
    return a <= b
end

local function key_gt(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return type_rank[ta] > type_rank[tb] end
    return a > b
end

local function key_ge(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return type_rank[ta] >= type_rank[tb] end
    return a >= b
end

--[[------------------------------------------------------------------------@@@
### Operators
@@@]]

F.op = {}

--[[@@@
```lua
F.op.land(a, b)             -- a and b
F.op.lor(a, b)              -- a or b
F.op.lxor(a, b)             -- (not a and b) or (not b and a)
F.op.lnot(a)                -- not a
```
> Logical operators
@@@]]

F.op.land = function(a, b) return a and b end
F.op.lor = function(a, b) return a or b end
F.op.lxor = function(a, b) return (not a and b) or (not b and a) end
F.op.lnot = function(a) return not a end

--[[@@@
```lua
F.op.band(a, b)             -- a & b
F.op.bor(a, b)              -- a | b
F.op.bxor(a, b)             -- a ~ b
F.op.bnot(a)                -- ~a
F.op.shl(a, b)              -- a << b
F.op.shr(a, b)              -- a >> b
```
> Bitwise operators
@@@]]

F.op.band = function(a, b) return a & b end
F.op.bor = function(a, b) return a | b end
F.op.bxor = function(a, b) return a ~ b end
F.op.bnot = function(a) return ~a end
F.op.shl = function(a, b) return a << b end
F.op.shr = function(a, b) return a >> b end

--[[@@@
```lua
F.op.eq(a, b)               -- a == b
F.op.ne(a, b)               -- a ~= b
F.op.lt(a, b)               -- a < b
F.op.le(a, b)               -- a <= b
F.op.gt(a, b)               -- a > b
F.op.ge(a, b)               -- a >= b
```
> Comparison operators
@@@]]

F.op.eq = function(a, b) return a == b end
F.op.ne = function(a, b) return a ~= b end
F.op.lt = function(a, b) return a < b end
F.op.le = function(a, b) return a <= b end
F.op.gt = function(a, b) return a > b end
F.op.ge = function(a, b) return a >= b end

F_op_eq = F.op.eq
F_op_lt = F.op.lt

--[[@@@
```lua
F.op.ueq(a, b)              -- a == b  (†)
F.op.une(a, b)              -- a ~= b  (†)
F.op.ult(a, b)              -- a < b   (†)
F.op.ule(a, b)              -- a <= b  (†)
F.op.ugt(a, b)              -- a > b   (†)
F.op.uge(a, b)              -- a >= b  (†)
```
> Universal comparison operators
  ((†) recursive comparisons on elements of possibly different Lua types)
@@@]]

F.op.ueq = universal_eq
F.op.une = universal_ne
F.op.ult = universal_lt
F.op.ule = universal_le
F.op.ugt = universal_gt
F.op.uge = universal_ge

--[[@@@
```lua
F.op.keq(a, b)              -- a == b  (†)
F.op.kne(a, b)              -- a ~= b  (†)
F.op.klt(a, b)              -- a < b   (†)
F.op.kle(a, b)              -- a <= b  (†)
F.op.kgt(a, b)              -- a > b   (†)
F.op.kge(a, b)              -- a >= b  (†)
```
> Universal comparison operators
  ((†) non recursive comparisons on elements of possibly different Lua types).
  The `kxx` functions are faster but less generic than `uxx`.
  They are more suitable for sorting keys (e.g. F.keys).
@@@]]

F.op.keq = key_eq
F.op.kne = key_ne
F.op.klt = key_lt
F.op.kle = key_le
F.op.kgt = key_gt
F.op.kge = key_ge

--[[@@@
```lua
F.op.add(a, b)              -- a + b
F.op.sub(a, b)              -- a - b
F.op.mul(a, b)              -- a * b
F.op.div(a, b)              -- a / b
F.op.idiv(a, b)             -- a // b
F.op.mod(a, b)              -- a % b
F.op.neg(a)                 -- -a
F.op.pow(a, b)              -- a ^ b
```
> Arithmetic operators
@@@]]

F.op.add = function(a, b) return a + b end
F.op.sub = function(a, b) return a - b end
F.op.mul = function(a, b) return a * b end
F.op.div = function(a, b) return a / b end
F.op.idiv = function(a, b) return a // b end
F.op.mod = function(a, b) return a % b end
F.op.neg = function(a) return -a end
F.op.pow = function(a, b) return a ^ b end

--[[@@@
```lua
F.op.concat(a, b)           -- a .. b
F.op.len(a)                 -- #a
```
> String/list operators
@@@]]

F.op.concat = function(a, b) return a..b end
F.op.len = function(a) return #a end

--[[------------------------------------------------------------------------@@@
### Basic data types
@@@]]

--[[@@@
```lua
F.maybe(a, f, b)
```
> Returns f(a) if f(a) is not nil, otherwise b
@@@]]
function F.maybe(a, f, b)
    local v = f(a)
    if v == nil then return b end
    return v
end

--[[@@@
```lua
F.default(x, def)
```
> Returns x if x is not nil, otherwise def
@@@]]
function F.default(x, def)
    if x == nil then return def end
    return x
end

--[[@@@
```lua
F.case(x) {
    t1 = v1,
    ...
    tn = vn,
    [F.Nil] = default_value,
}
```
> returns `vi` such that `ti == x` or `default_value` if no `ti` is equal to `x`.
@@@]]

function F.case(val)
    return function(cases)
        local x = cases[val]
        if x ~= nil then return x end
        return cases[Nil]
    end
end

--[[------------------------------------------------------------------------@@@
#### Tuples
@@@]]

--[[@@@
```lua
F.fst(xs)
xs:fst()
```
> Extract the first component of a list.
@@@]]

function F.fst(xs) return xs[1] end

--[[@@@
```lua
F.snd(xs)
xs:snd()
```
> Extract the second component of a list.
@@@]]

function F.snd(xs) return xs[2] end

--[[@@@
```lua
F.thd(xs)
xs:thd()
```
> Extract the third component of a list.
@@@]]

function F.thd(xs) return xs[3] end

--[[@@@
```lua
F.nth(n, xs)
xs:nth(n)
```
> Extract the n-th component of a list.
@@@]]

function F.nth(n, xs) return xs[n] end

--[[------------------------------------------------------------------------@@@
### Basic type classes
@@@]]

--[[@@@
```lua
F.comp(a, b)
```
> Comparison (-1, 0, 1)
@@@]]

F_comp = function(a, b)
    if a < b then return -1 end
    if a > b then return 1 end
    return 0
end
F.comp = F_comp

--[[@@@
```lua
F.ucomp(a, b)
```
> Comparison (-1, 0, 1) (using universal comparison operators)
@@@]]

F.ucomp = universal_comp

--[[@@@
```lua
F.max(a, b)
```
> max(a, b)
@@@]]

function F.max(a, b) if a >= b then return a else return b end end

--[[@@@
```lua
F.min(a, b)
```
> min(a, b)
@@@]]

function F.min(a, b) if a <= b then return a else return b end end

--[[@@@
```lua
F.succ(a)
```
> a + 1
@@@]]

function F.succ(a) return a + 1 end

--[[@@@
```lua
F.pred(a)
```
> a - 1
@@@]]

function F.pred(a) return a - 1 end

--[[------------------------------------------------------------------------@@@
### Numbers
@@@]]
--
--[[------------------------------------------------------------------------@@@
#### Numeric type classes
@@@]]

--[[@@@
```lua
F.negate(a)
```
> -a
@@@]]
function F.negate(a) return -a end

--[[@@@
```lua
F.abs(a)
```
> absolute value of a
@@@]]
F.abs = math.abs

--[[@@@
```lua
F.signum(a)
```
> sign of a (-1, 0 or +1)
@@@]]
function F.signum(a) return F_comp(a, 0) end

--[[@@@
```lua
F.quot(a, b)
```
> integer division truncated toward zero
@@@]]

function F.quot(a, b)
    return (a - fmod(a, b)) // b
end

--[[@@@
```lua
F.rem(a, b)
```
> integer remainder satisfying quot(a, b)*b + rem(a, b) == a, 0 <= rem(a, b) < abs(b)
@@@]]
F.rem = fmod

--[[@@@
```lua
F.quot_rem(a, b)
```
> simultaneous quot and rem
@@@]]

F_quot_rem = function(a, b)
    local r = fmod(a, b)
    local q = (a - r) // b
    return q, r
end
F.quot_rem = F_quot_rem

--[[@@@
```lua
F.div(a, b)
```
> integer division truncated toward negative infinity
@@@]]

function F.div(a, b)
    return a // b
end

--[[@@@
```lua
F.mod(a, b)
```
> integer modulus satisfying div(a, b)*b + mod(a, b) == a, 0 <= mod(a, b) < abs(b)
@@@]]

function F.mod(a, b)
    return a - b*(a//b)
end

--[[@@@
```lua
F.div_mod(a, b)
```
> simultaneous div and mod
@@@]]

F_div_mod = function(a, b)
    local q = a // b
    local r = a - b*q
    return q, r
end
F.div_mod = F_div_mod

--[[@@@
```lua
F.recip(a)
```
> Reciprocal fraction.
@@@]]

function F.recip(a) return 1 / a end

--[[@@@
```lua
F.pi
F.exp(x)
F.log(x), F.log(x, base)
F.log10(x), F.log2(x)
F.sqrt(x)
F.sin(x)
F.cos(x)
F.tan(x)
F.asin(x)
F.acos(x)
F.atan(x)
F.sinh(x)
F.cosh(x)
F.tanh(x)
F.asinh(x)
F.acosh(x)
F.atanh(x)
```
> standard math constants and functions
@@@]]
F.pi = math.pi
F.exp = math.exp
F.log = math.log
F.log10 = mathx.log10
F.log2 = mathx.log2
F.sqrt = math.sqrt
F.sin = math.sin
F.cos = math.cos
F.tan = math.tan
F.asin = math.asin
F.acos = math.acos
F.atan = math.atan
F.sinh = mathx.sinh
F.cosh = mathx.cosh
F.tanh = mathx.tanh
F.asinh = mathx.asinh
F.acosh = mathx.acosh
F.atanh = mathx.atanh

--[[@@@
```lua
F.proper_fraction(x)
```
> returns a pair (n, f) such that x = n+f, and:
>
> - n is an integral number with the same sign as x
> - f is a fraction with the same type and sign as x, and with absolute value less than 1.
@@@]]
F.proper_fraction = math.modf

--[[@@@
```lua
F.truncate(x)
```
> returns the integer nearest x between zero and x and the fractional part of x.
@@@]]
F.truncate = math.modf

--[[@@@
```lua
F.round(x)
```
> returns the nearest integer to x; the even integer if x is equidistant between two integers
@@@]]

F.round = mathx.round

--[[@@@
```lua
F.ceiling(x)
F.ceil(x)
```
> returns the least integer not less than x.
@@@]]
F.ceiling = math.ceil
F.ceil = F.ceiling

--[[@@@
```lua
F.floor(x)
```
> returns the greatest integer not greater than x.
@@@]]
F.floor = math.floor

--[[@@@
```lua
F.is_nan(x)
```
> True if the argument is an IEEE "not-a-number" (NaN) value
@@@]]

F.is_nan = mathx.isnan

--[[@@@
```lua
F.is_infinite(x)
```
> True if the argument is an IEEE infinity or negative infinity
@@@]]

F.is_infinite = mathx.isinf

--[[@@@
```lua
F.is_normalized(x)
```
> True if the argument is represented in normalized format
@@@]]

F.is_normalized = mathx.isnormal

--[[@@@
```lua
F.is_denormalized(x)
```
> True if the argument is too small to be represented in normalized format
@@@]]

function F.is_denormalized(x)
    return not isnormal(x)
end

--[[@@@
```lua
F.is_negative_zero(x)
```
> True if the argument is an IEEE negative zero
@@@]]

function F.is_negative_zero(x)
    return x == 0.0 and copysign(1, x) < 0
end

--[[@@@
```lua
F.atan2(y, x)
```
> computes the angle (from the positive x-axis) of the vector from the origin to the point (x, y).
@@@]]

F.atan2 = mathx.atan

--[[@@@
```lua
F.even(n)
F.odd(n)
```
> parity check
@@@]]

function F.even(n) return n&1 == 0 end

function F.odd(n) return n&1 == 1 end

--[[@@@
```lua
F.gcd(a, b)
F.lcm(a, b)
```
> Greatest Common Divisor and Least Common Multiple of a and b.
@@@]]

do

local function gcd(a, b)
    a, b = abs(a), abs(b)
    while b > 0 do
        a, b = b, a%b
    end
    return a
end

local function lcm(a, b)
    return abs(a // gcd(a, b) * b)
end

F.gcd, F.lcm = gcd, lcm

end

--[[------------------------------------------------------------------------@@@
### Miscellaneous functions
@@@]]

--[[@@@
```lua
F.id(x)
```
> Identity function.
@@@]]

function F.id(...) return ... end

--[[@@@
```lua
F.const(...)
```
> Constant function. const(...)(y) always returns ...
@@@]]

F_const = function(...)
    local val = t_pack(...)
    return function(...) ---@diagnostic disable-line:unused-vararg
        return t_unpack(val)
    end
end
F.const = F_const

--[[@@@
```lua
F.compose(fs)
```
> Function composition. compose{f, g, h}(...) returns f(g(h(...))).
@@@]]

function F.compose(fs)
    local n = #fs
    local function apply(i, ...)
        if i > 0 then return apply(i-1, fs[i](...)) end
        return ...
    end
    return function(...)
        return apply(n, ...)
    end
end

--[[@@@
```lua
F.flip(f)
```
> takes its (first) two arguments in the reverse order of f.
@@@]]

function F.flip(f)
    return function(a, b, ...)
        return f(b, a, ...)
    end
end

--[[@@@
```lua
F.curry(f)
```
> curry(f)(x)(...) calls f(x, ...)
@@@]]

function F.curry(f)
    return function(x)
        return function(...)
            return f(x, ...)
        end
    end
end

--[[@@@
```lua
F.uncurry(f)
```
> uncurry(f)(x, ...) calls f(x)(...)
@@@]]

function F.uncurry(f)
    return function(x, ...)
        return f(x)(...)
    end
end

--[[@@@
```lua
F.partial(f, ...)
```
> F.partial(f, xs)(ys) calls f(xs..ys)
@@@]]

function F.partial(f, ...)
    local n = select("#", ...)
    if n == 0 then return f end
    if n == 1 then local x1                     = ... return function(...) return f(x1, ...) end end
    if n == 2 then local x1, x2                 = ... return function(...) return f(x1, x2, ...) end end
    if n == 3 then local x1, x2, x3             = ... return function(...) return f(x1, x2, x3, ...) end end
    if n == 4 then local x1, x2, x3, x4         = ... return function(...) return f(x1, x2, x3, x4, ...) end end
    if n == 5 then local x1, x2, x3, x4, x5     = ... return function(...) return f(x1, x2, x3, x4, x5, ...) end end
    if n == 6 then local x1, x2, x3, x4, x5, x6 = ... return function(...) return f(x1, x2, x3, x4, x5, x6, ...) end end
    local xs = t_pack(...)
    local xn = xs.n
    return function(...)
        local ys = t_pack(...)
        local yn = ys.n
        t_move(ys, 1, yn, xn+1, xs)
        return f(t_unpack(xs, 1, xn+yn))
    end
end

--[[@@@
```lua
F.call(f, ...)
```
> calls `f(...)`
@@@]]

function F.call(f, ...)
    return f(...)
end

--[[@@@
```lua
F.until_(p, f, x)
```
> yields the result of applying f until p holds.
@@@]]

function F.until_(p, f, x)
    while not p(x) do
        x = f(x)
    end
    return x
end

--[[@@@
```lua
F.error(message, level)
F.error_without_stack_trace(message, level)
```
> stops execution and displays an error message (with out without a stack trace).
@@@]]

do

local function err(msg, level, tb)
    level = (level or 1) + 2
    local info = debug.getinfo(level)
    local file = info.short_src
    local line = info.currentline

    msg = (function()
        if type(msg) == "string" then return msg end
        local msg_mt = getmetatable(msg)
        if msg_mt and msg_mt.__tostring then
            local str = tostring(msg)
            if type(str) == "string" then return str end
        end
        return string.format("(error object is a %s value)", type(msg))
    end)()

    msg = t_concat{arg[0] or "LuaX", ": ", file, ":", line, ": ", msg}
    io.stderr:write(tb and debug.traceback(msg, level) or msg, "\n")
    os.exit(1)
end

function F.error(message, level) err(message, level, true) end

function F.error_without_stack_trace(message, level) err(message, level, false) end

end

--[[@@@
```lua
F.prefix(pre)
```
> returns a function that adds the prefix pre to a string
@@@]]

function F.prefix(pre)
    return function(s) return pre..s end
end

--[[@@@
```lua
F.suffix(suf)
```
> returns a function that adds the suffix suf to a string
@@@]]

function F.suffix(suf)
    return function(s) return s..suf end
end

--[[@@@
```lua
F.memo1(f)
```
> returns a memoized function (one argument)
>
> Note that the memoized function has a `reset` method to forget all the previously computed values.
@@@]]

function F.memo1(f)
    local mem = {}
    return setmetatable({}, {
        __index = {
            reset = function(_) mem = {} end,
        },
        __call = function(_, k)
            local v = mem[k]
            if v then return t_unpack(v) end
            v = t_pack(f(k))
            mem[k] = v
            return t_unpack(v)
        end,
    })
end

--[[@@@
```lua
F.memo(f)
```
> returns a memoized function (any number of arguments)
>
> Note that the memoized function has a `reset` method to forget all the previously computed values.
@@@]]

function F.memo(f)
    local _nil = {}
    local _value = {}
    local mem = {}
    return setmetatable({}, {
        __index = {
            reset = function(_) mem = {} end,
        },
        __call = function(_, ...)
            local cur = mem
            for i = 1, select("#", ...) do
                local k = select(i, ...) or _nil
                cur[k] = cur[k] or {}
                cur = cur[k]
            end
            cur[_value] = cur[_value] or t_pack(f(...))
            return t_unpack(cur[_value])
        end,
    })
end

--[[------------------------------------------------------------------------@@@
## Converting to and from string
@@@]]

--[[------------------------------------------------------------------------@@@
### Converting to string
@@@]]

--[[@@@
```lua
F.show(x, [opt])
```
> Convert x to a string
>
> `opt` is an optional table that customizes the output string:
>
>   - `opt.int`: integer format
>   - `opt.flt`: floating point number format
>   - `opt.indent`: number of spaces use to indent tables (`nil` for a single line output)
@@@]]

do

local default_show_options = {
    int = "%s",
    flt = "%s",
    indent = nil,
    lt = F.op.klt,
}

local keywords = {
    ["and"]=true,       ["break"]=true,     ["do"]=true,        ["else"]=true,      ["elseif"]=true,    ["end"]=true,
    ["false"]=true,     ["for"]=true,       ["function"]=true,  ["global"]=true,    ["goto"]=true,      ["if"]=true,
    ["in"]=true,        ["local"]=true,     ["nil"]=true,       ["not"]=true,       ["or"]=true,        ["repeat"]=true,
    ["return"]=true,    ["then"]=true,      ["true"]=true,      ["until"]=true,     ["while"]=true,
}

function F.show(x, opt)

    opt = F_merge{default_show_options, opt}
    local opt_indent = opt.indent
    local opt_int = opt.int
    local opt_flt = opt.flt
    local opt_lt = opt.lt

    local tokens = {}
    local function emit(token) tokens[#tokens+1] = token end
    local function drop() t_remove(tokens) end

    local stack = {}
    local function push(val) stack[#stack + 1] = val end
    local function pop() t_remove(stack) end
    local function in_stack(val)
        for i = 1, #stack do
            if rawequal(stack[i], val) then return true end
        end
    end

    local tabs = 0

    local function fmt(val)
        if type(val) == "table" then
            if in_stack(val) then
                emit "{...}" -- recursive table
            else
                push(val)
                local need_nl = false
                emit "{"
                if opt_indent then tabs = tabs + opt_indent end
                local n = #val
                for i = 1, n do
                    fmt(val[i])
                    emit ", "
                end
                local first_field = true
                for k, v in F_pairs(val, opt_lt) do
                    if not (type(k) == "number" and math_type(k) == "integer" and 1 <= k and k <= #val) then
                        if first_field and opt_indent and n > 1 then drop() emit "," end
                        first_field = false
                        need_nl = opt_indent ~= nil
                        if opt_indent then emit "\n" emit(s_rep(" ", tabs)) end
                        if type(k) == "string" and s_match(k, "^[%a_][%w_]*$") and not keywords[k] then
                            emit(k)
                        else
                            emit "[" fmt(k) emit "]"
                        end
                        if opt_indent then emit " = " else emit "=" end
                        fmt(v)
                        if opt_indent then emit "," else emit ", " end
                        n = n + 1
                    end
                end
                if n > 0 and not need_nl then drop() end
                if need_nl then emit "\n" end
                if opt_indent then tabs = tabs - opt_indent end
                if opt_indent and need_nl then emit(s_rep(" ", tabs)) end
                emit "}"
                pop()
            end
        elseif type(val) == "number" then
            if math_type(val) == "integer" then
                emit(s_format(opt_int, val))
            elseif math_type(val) == "float" then
                emit(s_gsub(s_format(opt_flt, val), ",", "."))
            else
                emit(s_format("%s", val))
            end
        elseif type(val) == "string" then
            emit(s_format("%q", val))
        else
            emit(s_format("%s", val))
        end
    end

    fmt(x)
    return t_concat(tokens)

end

end

--[[------------------------------------------------------------------------@@@
### Converting from string
@@@]]

--[[@@@
```lua
F.read(s)
```
> Convert s to a Lua value
@@@]]

function F.read(s)
    local chunk, msg = load("return "..s)
    if chunk == nil then return nil, msg end
    local ret = t_pack(pcall(chunk))
    local status, value = ret[1], t_pack(t_unpack(ret, 2, ret.n))
    if not status then return nil, t_unpack(value) end
    return t_unpack(value)
end

--[[------------------------------------------------------------------------@@@
## Table construction
@@@]]

--[[@@@
```lua
F.clone(t)
```
> `F.clone(t)` clones the first level of `t`.
@@@]]

F_clone = function(t)
    local t2 = {}
    for k, v in pairs(t) do t2[k] = v end
    return setmetatable(t2, getmetatable(t))
end
F.clone = F_clone

--[[@@@
```lua
F.deep_clone(t)
```
> `F.deep_clone(t)` recursively clones `t`.
@@@]]

function F.deep_clone(t)
    local function go(t1)
        if type(t1) ~= "table" then return t1 end
        local t2 = {}
        for k, v in pairs(t1) do t2[k] = go(v) end
        return setmetatable(t2, getmetatable(t1))
    end
    return setmetatable(go(t), getmetatable(t))
end

--[[@@@
```lua
F.rep(x, n)
```
> Returns a list of length n with x the value of every element.
@@@]]

function F.rep(x, n)
    local xs = t_create_safe(n)
    for i = 1, n do
        xs[i] = x
    end
    return xs
end

--[[@@@
```lua
F.range(a)
F.range(a, b)
F.range(a, b, step)
```
> Returns a range [1, a], [a, b] or [a, a+step, ... b]
@@@]]

function F.range(a, b, step)
    step = step or 1
    if step == 0 then return nil, "range step can not be zero" end
    if b == nil then a, b = 1, a end
    local r = t_create_safe(ceil((b-a)/step) + 1)
    for x = a, b, step do r[#r+1] = x end
    return r
end

--[[@@@
```lua
F.concat{xs1, xs2, ... xsn}
```
> concatenates lists
@@@]]

F_concat = function(xss)
    local ys = t_create(F_sum(F_map(xss, F.op.len)))
    for i = 1, #xss do
        local xs = xss[i]
        t_move(xs, 1, #xs, #ys+1, ys)
    end
    return ys
end
F.concat = F_concat

--[[@@@
```lua
F.flatten(xs, [leaf])
```
> Returns a flat list with all elements recursively taken from xs.
  The optional `leaf` parameter is a predicate that can stop `flatten` on some kind of nodes.
  By default, `flatten` only recurses on tables with no metatable or on `F` tables.
@@@]]

do

local function default_leaf(x)
    -- by default, a table is a leaf if it has a metatable and is not an F' list
    return getmetatable(x) ~= nil
end

F_flatten = function(xs, leaf)
    leaf = leaf or default_leaf
    local zs = {}
    local function f(ys)
        for i = 1, #ys do
            local x = ys[i]
            if type(x) == "table" and not leaf(x) then
                f(x)
            else
                zs[#zs+1] = x
            end
        end
    end
    f(xs)
    return zs
end
F.flatten = F_flatten

end

--[=[@@@
```lua
F.str({s1, s2, ... sn}, [separator, [last_separator]])
```
> concatenates strings (separated with an optional separator) and returns a string.
@@@]=]

function F.str(ss, sep, last_sep)
    if last_sep then
        if #ss <= 1 then return ss[1] or "" end
        return t_concat({t_concat(ss, sep, 1, #ss-1), ss[#ss]}, last_sep)
    else
        return t_concat(ss, sep)
    end
end

--[[@@@
```lua
F.from_set(ks, [f])
```
> Build a map from a set of keys and a function which for each key computes its value.
> The default `f` value is `F.const(true)` to just build a set of keys.
@@@]]

F_from_set = function(ks, f)
    f = f or F.const(true)
    local t = t_create(0, #ks)
    for i = 1, #ks do
        local k = ks[i]
        t[k] = f(k)
    end
    return t
end
F.from_set = F_from_set

--[[@@@
```lua
F.from_list(kvs)
```
> Build a map from a list of key/value pairs.
@@@]]

function F.from_list(kvs)
    local t = t_create(0, #kvs)
    for i = 1, #kvs do
        local k, v = t_unpack(kvs[i])
        t[k] = v
    end
    return t
end

--[[------------------------------------------------------------------------@@@
## Iterators
@@@]]

--[[@@@
```lua
F.pairs(t, [comp_lt])
F.ipairs(xs, [comp_lt])
```
> behave like the Lua `pairs` and `ipairs` iterators.
> `F.pairs` sorts keys using the function `comp_lt` or the default `<=` operator for keys (`F.op.klt`).
@@@]]

F.ipairs = ipairs

F_pairs = function(t, comp_lt)
    local ks = F_keys(t, comp_lt)
    local i = 0
    return function()
        i = i+1
        local k = ks[i]
        return k, t[k]
    end
end
F.pairs = F_pairs

--[[@@@
```lua
F.keys(t, [comp_lt])
F.values(t, [comp_lt])
F.items(t, [comp_lt])
```
> returns the list of keys, values or pairs of keys/values (same order than F.pairs).
@@@]]

F_keys = function(t, comp_lt)
    comp_lt = comp_lt or key_lt
    local ks = {}
    for k, _ in pairs(t) do ks[#ks+1] = k end
    t_sort(ks, comp_lt)
    return ks
end
F.keys = F_keys

function F.values(t, comp_lt)
    local ks = F_keys(t, comp_lt)
    local vs = t_create(#ks)
    for i = 1, #ks do vs[i] = t[ks[i]] end
    return vs
end

function F.items(t, comp_lt)
    local ks = F_keys(t, comp_lt)
    local kvs = t_create(#ks)
    for i = 1, #ks do local k = ks[i]; kvs[i] = {k, t[k]} end
    return kvs
end

--[[------------------------------------------------------------------------@@@
## Table extraction
@@@]]

--[[@@@
```lua
F.head(xs)
F.last(xs)
```
> returns the first element (head) or the last element (last) of a list.
@@@]]

F_head = function(xs) return xs[1] end
F.head = F_head

F_last = function(xs) return xs[#xs] end
F.last = F_last

--[[@@@
```lua
F.tail(xs)
F.init(xs)
```
> returns the list after the head (tail) or before the last element (init).
@@@]]

F_tail = function(xs)
    local tail = t_move(xs, 2, #xs, 1, {})
    return tail
end
F.tail = F_tail

F_init = function(xs)
    local init = t_move(xs, 1, #xs-1, 1, {})
    return init
end
F.init = F_init

--[[@@@
```lua
F.uncons(xs)
```
> returns the head and the tail of a list.
@@@]]

function F.uncons(xs) return F_head(xs), F_tail(xs) end

--[[@@@
```lua
F.unpack(xs, [ i, [j] ])
```
> returns the elements of xs between indices i and j
@@@]]

F.unpack = table.unpack

--[[@@@
```lua
F.take(xs, n)
```
> Returns the prefix of xs of length n.
@@@]]

F_take = function(xs, n)
    local ys = t_move(xs, 1, n, 1, {})
    return ys
end
F.take = F_take

--[[@@@
```lua
F.drop(xs, n)
```
> Returns the suffix of xs after the first n elements.
@@@]]

F_drop = function(xs, n)
    local ys = t_move(xs, n+1, #xs, 1, {})
    return ys
end
F.drop = F_drop

--[[@@@
```lua
F.split_at(xs, n)
```
> Returns a tuple where first element is xs prefix of length n and second element is the remainder of the list.
@@@]]

do

local function F_split_at(xs, n)
    return F_take(xs, n), F_drop(xs, n)
end
F.split_at = F_split_at

end

--[[@@@
```lua
F.take_while(xs, p)
```
> Returns the longest prefix (possibly empty) of xs of elements that satisfy p.
@@@]]

F_take_while = function(xs, p)
    local i = 1
    while i <= #xs and p(xs[i]) do i = i+1 end
    local ys = t_move(xs, 1, i-1, 1, {})
    return ys
end
F.take_while = F_take_while

--[[@@@
```lua
F.drop_while(xs, p)
```
> Returns the suffix remaining after `take_while(xs, p)`{.lua}.
@@@]]

F_drop_while = function(xs, p)
    local i = 1
    while i <= #xs and p(xs[i]) do i = i+1 end
    local zs = t_move(xs, i, #xs, 1, {})
    return zs
end
F.drop_while = F_drop_while

--[[@@@
```lua
F.drop_while_end(xs, p)
```
> Drops the largest suffix of a list in which the given predicate holds for all elements.
@@@]]

F_drop_while_end = function(xs, p)
    local i = #xs
    while i > 0 and p(xs[i]) do i = i-1 end
    local zs = t_move(xs, 1, i, 1, {})
    return zs
end
F.drop_while_end = F_drop_while_end

--[[@@@
```lua
F.span(xs, p)
```
> Returns a tuple where first element is longest prefix (possibly empty) of xs of elements that satisfy p and second element is the remainder of the list.
@@@]]

do

local function F_span(xs, p)
    local i = 1
    while i <= #xs and p(xs[i]) do i = i+1 end
    local ys = t_move(xs, 1, i-1, 1, {})
    local zs = t_move(xs, i, #xs, 1, {})
    return ys, zs
end
F.span = F_span

end

--[[@@@
```lua
F.break_(xs, p)
```
> Returns a tuple where first element is longest prefix (possibly empty) of xs of elements that do not satisfy p and second element is the remainder of the list.
@@@]]

do

local function F_break(xs, p)
    local i = 1
    while i <= #xs and not p(xs[i]) do i = i+1 end
    local ys = t_move(xs, 1, i-1, 1, {})
    local zs = t_move(xs, i, #xs, 1, {})
    return ys, zs
end
F.break_ = F_break

end

--[[@@@
```lua
F.strip_prefix(xs, prefix)
```
> Drops the given prefix from a list.
@@@]]

do

local function F_strip_prefix(xs, prefix)
    for i = 1, #prefix do
        if xs[i] ~= prefix[i] then return nil end
    end
    local ys = t_move(xs, #prefix+1, #xs, 1, {})
    return ys
end
F.strip_prefix = F_strip_prefix

end

--[[@@@
```lua
F.strip_suffix(xs, suffix, xs)
```
> Drops the given suffix from a list.
@@@]]

do

local function F_strip_suffix(xs, suffix)
    for i = 1, #suffix do
        if xs[#xs-#suffix+i] ~= suffix[i] then return nil end
    end
    local ys = t_move(xs, 1, #xs-#suffix, 1, {})
    return ys
end
F.strip_suffix = F_strip_suffix

end

--[[@@@
```lua
F.group(xs, [comp_eq])
```
> Returns a list of lists such that the concatenation of the result is equal to the argument. Moreover, each sublist in the result contains only equal elements.
@@@]]

function F.group(xs, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local yss = {}
    if #xs == 0 then return yss end
    local y = xs[1]
    local ys = {y}
    for i = 2, #xs do
        local x = xs[i]
        if comp_eq(x, y) then
            ys[#ys+1] = x
        else
            yss[#yss+1] = ys
            y = x
            ys = {y}
        end
    end
    yss[#yss+1] = ys
    return yss
end

--[[@@@
```lua
F.inits(xs)
```
> Returns all initial segments of the argument, shortest first.
@@@]]

function F.inits(xs)
    local yss = t_create(#xs+1)
    for i = 0, #xs do
        local ys = t_move(xs, 1, i, 1, {})
        yss[#yss+1] = ys
    end
    return yss
end

--[[@@@
```lua
F.tails(xs)
```
> Returns all final segments of the argument, longest first.
@@@]]

function F.tails(xs)
    local yss = t_create(#xs+1)
    for i = 1, #xs+1 do
        local ys = t_move(xs, i, #xs, 1, {})
        yss[#yss+1] = ys
    end
    return yss
end

--[[@@@
```lua
F.sub(xs, i, [j])
```
> Returns the sublist of `xs` that starts at `i` and continues until `j`.
> `i` and `j` can be negative (see `string.sub`).
@@@]]

function F.sub(xs, i, j)
    j = j or -1
    local n = #xs
    if i < 0 then i = n+1 + i end
    if j < 0 then j = n+1 + j end
    local ys = t_create_safe(j-i+1)
    for k = i, j do
        ys[#ys+1] = xs[k]
    end
    return ys
end

--[[------------------------------------------------------------------------@@@
## Predicates
@@@]]

--[[@@@
```lua
F.is_prefix_of(prefix, xs)
```
> Returns `true` iff `xs` starts with `prefix`
@@@]]

F_is_prefix_of = function(prefix, xs)
    for i = 1, #prefix do
        if xs[i] ~= prefix[i] then return false end
    end
    return true
end
F.is_prefix_of = F_is_prefix_of

--[[@@@
```lua
F.is_suffix_of(suffix, xs)
```
> Returns `true` iff `xs` ends with `suffix`
@@@]]

F_is_suffix_of = function(suffix, xs)
    for i = 1, #suffix do
        if xs[#xs-#suffix+i] ~= suffix[i] then return false end
    end
    return true
end
F.is_suffix_of = F_is_suffix_of

--[[@@@
```lua
F.is_infix_of(infix, xs)
```
> Returns `true` iff `xs` contains `infix`
@@@]]

F_is_infix_of = function(infix, xs)
    for i = 1, #xs-#infix+1 do
        local found = true
        for j = 1, #infix do
            if xs[i+j-1] ~= infix[j] then found = false; break end
        end
        if found then return true end
    end
    return false
end
F.is_infix_of = F_is_infix_of

--[[@@@
```lua
F.has_prefix(xs, prefix)
```
> Returns `true` iff `xs` starts with `prefix`
@@@]]

F.has_prefix = function(xs, prefix) return F_is_prefix_of(prefix, xs) end

--[[@@@
```lua
F.has_suffix(xs, suffix)
```
> Returns `true` iff `xs` ends with `suffix`
@@@]]

F.has_suffix = function(xs, suffix) return F_is_suffix_of(suffix, xs) end

--[[@@@
```lua
F.has_infix(xs, infix)
```
> Returns `true` iff `xs` caontains `infix`
@@@]]

F.has_infix = function(xs, infix) return F_is_infix_of(infix, xs) end

--[[@@@
```lua
F.is_subsequence_of(seq, xs)
```
> Returns `true` if all the elements of the first list occur, in order, in the second. The elements do not have to occur consecutively.
@@@]]

function  F.is_subsequence_of(seq, xs, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local i = 1
    local j = 1
    while j <= #xs do
        if i > #seq then return true end
        if comp_eq(xs[j], seq[i]) then
            i = i+1
        end
        j = j+1
    end
    return false
end

--[[@@@
```lua
F.is_submap_of(t1, t2)
```
> returns true if all keys in t1 are in t2.
@@@]]

function F.is_submap_of(t1, t2)
    for k, _ in pairs(t1) do
        if t2[k] == nil then return false end
    end
    return true
end

--[[@@@
```lua
F.map_contains(t1, t2)
```
> returns true if all keys in t2 are in t1.
@@@]]

function F.map_contains(t1, t2)
    for k, _ in pairs(t2) do
        if t1[k] == nil then return false end
    end
    return true
end

--[[@@@
```lua
F.is_proper_submap_of(t1, t2)
```
> returns true if all keys in t1 are in t2 and t1 keys and t2 keys are different.
@@@]]

function F.is_proper_submap_of(t1, t2)
    for k, _ in pairs(t1) do
        if t2[k] == nil then return false end
    end
    for k, _ in pairs(t2) do
        if t1[k] == nil then return true end
    end
    return false
end

--[[@@@
```lua
F.map_strictly_contains(t1, t2)
```
> returns true if all keys in t2 are in t1.
@@@]]

function F.map_strictly_contains(t1, t2)
    for k, _ in pairs(t2) do
        if t1[k] == nil then return false end
    end
    for k, _ in pairs(t1) do
        if t2[k] == nil then return true end
    end
    return false
end

--[[------------------------------------------------------------------------@@@
## Searching
@@@]]

--[[@@@
```lua
F.elem(xs, x, [comp_eq])
```
> Returns `true` if x occurs in xs (using the optional comp_eq function).
@@@]]

do

local F_elem = function(xs, x, comp_eq)
    comp_eq = comp_eq or F_op_eq
    for i = 1, #xs do
        if comp_eq(xs[i], x) then return true end
    end
    return false
end
F.elem = F_elem

end

--[[@@@
```lua
F.not_elem(xs, x, [comp_eq])
```
> Returns `true` if x does not occur in xs (using the optional comp_eq function).
@@@]]

do

local function F_not_elem(xs, x, comp_eq)
    comp_eq = comp_eq or F_op_eq
    for i = 1, #xs do
        if comp_eq(xs[i], x) then return false end
    end
    return true
end
F.not_elem = F_not_elem

end

--[[@@@
```lua
F.lookup(xys, x, [comp_eq])
```
> Looks up a key `x` in an association list (using the optional comp_eq function).
@@@]]

do

local function F_lookup(xys, x, comp_eq)
    comp_eq = comp_eq or F_op_eq
    for i = 1, #xys do
        if comp_eq(xys[i][1], x) then return xys[i][2] end
    end
    return nil
end
F.lookup = F_lookup

end

--[[@@@
```lua
F.find(xs, p)
```
> Returns the leftmost element of xs matching the predicate p.
@@@]]

do

local function F_find(xs, p)
    for i = 1, #xs do
        local x = xs[i]
        if p(x) then return x end
    end
    return nil
end
F.find = F_find

end

--[[@@@
```lua
F.filter(xs, p)
```
> Returns the list of those elements that satisfy the predicate p(x).
@@@]]

local function F_filter(xs, p)
    local ys = {}
    for i = 1, #xs do
        local x = xs[i]
        if p(x) then ys[#ys+1] = x end
    end
    return ys
end
F.filter = F_filter

--[[@@@
```lua
F.filter_eq(xs, y)
F.filter_ne(xs, y)
F.filter_lt(xs, y)
F.filter_le(xs, y)
F.filter_gt(xs, y)
F.filter_ge(xs, y)
```
> Returns the list of those elements that satisfy the predicate
  F.op.eq(x, y), f.op.ne(x, y), f.op.lt(x, y), f.op.le(x, y), f.op.gt(x, y), f.op.ge(x, y).
@@@]]

--[[@@@
```lua
F.filter_ueq(xs, y)
F.filter_une(xs, y)
F.filter_ult(xs, y)
F.filter_ule(xs, y)
F.filter_ugt(xs, y)
F.filter_uge(xs, y)
```
> Returns the list of those elements that satisfy the predicate
  F.op.ueq(x, y), f.op.une(x, y), f.op.ult(x, y), f.op.ule(x, y), f.op.ugt(x, y), f.op.uge(x, y).
@@@]]

--[[@@@
```lua
F.filter_keq(xs, y)
F.filter_kne(xs, y)
F.filter_klt(xs, y)
F.filter_kle(xs, y)
F.filter_kgt(xs, y)
F.filter_kge(xs, y)
```
> Returns the list of those elements that satisfy the predicate
  F.op.keq(x, y), f.op.kne(x, y), f.op.klt(x, y), f.op.kle(x, y), f.op.kgt(x, y), f.op.kge(x, y).
@@@]]

for _, op in ipairs{"eq", "ne", "lt", "le", "gt", "ge"} do
    for _, t in ipairs{"", "u", "k"} do
        local f = F.op[t..op]
        F["filter_"..t..op] = function(xs, y) return F_filter(xs, function(x) return f(x, y) end) end
    end
end

--[[@@@
```lua
F.filteri(xs, p)
```
> Returns the list of those elements that satisfy the predicate p(i, x).
@@@]]

do

local function F_filteri(xs, p)
    local ys = {}
    for i = 1, #xs do
        local x = xs[i]
        if p(i, x) then ys[#ys+1] = x end
    end
    return ys
end
F.filteri = F_filteri

end

--[[@@@
```lua
F.filter2t(xs, p)
```
> filters the elements of `xs` with `p` and returns the table `{p(xs[1])=xs[1], p(xs[2])=xs[2], ...}`
> where `p(x)` is a predicate that returns the key for `x` in the returned table (`nil` to reject `x`).
@@@]]

do

local function F_filter2t(xs, p)
    local t = {}
    for i = 1, #xs do
        local v = xs[i]
        local k = p(v)
        if k~=nil then rawset(t, k, v) end
    end
    return t
end
F.filter2t = F_filter2t

end

--[[@@@
```lua
F.filteri2t(xs, p)
```
> filters the elements of `xs` with `p` and returns the table `{p(1, xs[1])=xs[1], p(2, xs[2])=xs[2], ...}`
> where `p(i, x)` is a predicate that returns the key for `x` in the returned table (`nil` to reject `x`).
@@@]]

do

local function F_filteri2t(xs, p)
    local t = {}
    for i = 1, #xs do
        local v = xs[i]
        local k = p(i, v)
        if k~=nil then rawset(t, k, v) end
    end
    return t
end
F.filteri2t = F_filteri2t

end

--[[@@@
```lua
F.filtert(t, p)
```
> Returns the table of those values that satisfy the predicate p(v).
@@@]]

do

local function F_filtert(t, p)
    local t2 = {}
    for k, v in pairs(t) do
        if p(v) then t2[k] = v end
    end
    return t2
end
F.filtert = F_filtert

end

--[[@@@
```lua
F.filterk(t, p)
```
> Returns the table of those values that satisfy the predicate p(k, v).
@@@]]

F_filterk = function(t, p)
    local t2 = {}
    for k, v in pairs(t) do
        if p(k, v) then t2[k] = v end
    end
    return t2
end
F.filterk = F_filterk

--[[@@@
```lua
F.filtert2a(t, p)
```
> filters `t` with `p` and returns the array `{t[k1], t[k2], ...}` for all `t[ki]` that satisfy `p(t[ki])`.
@@@]]

do

local function F_filtert2a(t, p)
    local ys = {}
    for _, v in F_pairs(t) do
        if p(v) then ys[#ys+1] = v end
    end
    return ys
end
F.filtert2a = F_filtert2a

end

--[[@@@
```lua
F.filterk2a(t, p)
```
> filters `t` with `p` and returns the array `{t[k1], t[k2], ...}` for all `t[ki]` that satisfy `p(ki, t[ki])`.
@@@]]

do

local function F_filterk2a(t, p)
    local ys = {}
    for k, v in F_pairs(t) do
        if p(k, v) then ys[#ys+1] = v end
    end
    return ys
end
F.filterk2a = F_filterk2a

end

--[[@@@
```lua
F.restrict_keys(t, ks)
```
> Restrict a map to only those keys found in a list.
@@@]]

function F.restrict_keys(t, ks)
    local kset = F_from_set(ks, F_const(true))
    local function p(k, _) return kset[k] end
    return F_filterk(t, p)
end

--[[@@@
```lua
F.without_keys(t, ks)
```
> Remove all keys in a list from a map.
@@@]]

function F.without_keys(t, ks)
    local kset = F_from_set(ks, F_const(true))
    local function p(k, _) return not kset[k] end
    return F_filterk(t, p)
end

--[[@@@
```lua
F.partition(xs, p)
```
> Returns the pair of lists of elements which do and do not satisfy the predicate, respectively.
@@@]]

do

local function F_partition(xs, p)
    local ys = {}
    local zs = {}
    for i = 1, #xs do
        local x = xs[i]
        if p(x) then ys[#ys+1] = x else zs[#zs+1] = x end
    end
    return ys, zs
end
F.partition = F_partition

end

--[[@@@
```lua
F.table_partition(t, p)
```
> Partition the map according to a predicate. The first map contains all elements that satisfy the predicate, the second all elements that fail the predicate.
@@@]]

do

local function F_table_partition(t, p)
    local t1, t2 = {}, {}
    for k, v in pairs(t) do
        if p(v) then t1[k] = v else t2[k] = v end
    end
    return t1, t2
end
F.table_partition = F_table_partition

end

--[[@@@
```lua
F.table_partition_with_key(t, p)
```
> Partition the map according to a predicate. The first map contains all elements that satisfy the predicate, the second all elements that fail the predicate.
@@@]]

do

local function F_table_partition_with_key(t, p)
    local t1, t2 = {}, {}
    for k, v in pairs(t) do
        if p(k, v) then t1[k] = v else t2[k] = v end
    end
    return t1, t2
end
F.table_partition_with_key = F_table_partition_with_key

end

--[[@@@
```lua
F.elem_index(xs, x)
```
> Returns the index of the first element in the given list which is equal to the query element.
@@@]]

do

local function F_elem_index(xs, x)
    for i = 1, #xs do
        if x == xs[i] then return i end
    end
    return nil
end
F.elem_index = F_elem_index

end

--[[@@@
```lua
F.elem_indices(xs, x)
```
> Returns the indices of all elements equal to the query element, in ascending order.
@@@]]

do

local function F_elem_indices(xs, x)
    local indices = {}
    for i = 1, #xs do
        if x == xs[i] then indices[#indices+1] = i end
    end
    return indices
end
F.elem_indices = F_elem_indices

end

--[[@@@
```lua
F.find_index(xs, p)
```
> Returns the index of the first element in the list satisfying the predicate.
@@@]]

do

local function F_find_index(xs, p)
    for i = 1, #xs do
        if p(xs[i]) then return i end
    end
    return nil
end
F.find_index = F_find_index

end

--[[@@@
```lua
F.find_indices(xs, p)
```
> Returns the indices of all elements satisfying the predicate, in ascending order.
@@@]]

do

local function F_find_indices(xs, p)
    local indices = {}
    for i = 1, #xs do
        if p(xs[i]) then indices[#indices+1] = i end
    end
    return indices
end
F.find_indices = F_find_indices

end

--[[------------------------------------------------------------------------@@@
## Table size
@@@]]

--[[@@@
```lua
F.null(xs)
F.null(t)
```
> checks wether a list or a table is empty.
@@@]]

F_null = function(t)
    return next(t) == nil
end
F.null = F_null

--[[@@@
```lua
#xs
F.length(xs)
```
> Length of a list.
@@@]]

F_length = function(xs)
    return #xs
end
F.length = F_length

--[[@@@
```lua
F.size(t)
```
> Size of a table (number of (key, value) pairs).
@@@]]

function F.size(t)
    local n = 0
    for _, _ in pairs(t) do
        n = n+1
    end
    return n
end

--[[------------------------------------------------------------------------@@@
## Table transformations
@@@]]

--[[@@@
```lua
F.map(xs, f)
```
> maps `f` to the elements of `xs` and returns `{f(xs[1]), f(xs[2]), ...}`
> (`nil` values are ignored)
@@@]]

F_map = function(xs, f)
    local ys = t_create(#xs)
    for i = 1, #xs do ys[#ys+1] = f(xs[i]) end
    return ys
end
F.map = F_map

--[[@@@
```lua
F.mapi(xs, f)
```
> maps `f` to the indices and elements of `xs` and returns `{f(1, xs[1]), f(2, xs[2]), ...}`
> (`nil` values are ignored)
@@@]]

do

local function F_mapi(xs, f)
    local ys = t_create(#xs)
    for i = 1, #xs do ys[#ys+1] = f(i, xs[i]) end
    return ys
end
F.mapi = F_mapi

end

--[[@@@
```lua
F.map2t(xs, f)
```
> maps `f` to the elements of `xs` and returns the table `{fk(xs[1])=fv(xs[1]), fk(xs[2])=fv(xs[2]), ...}`
> where `f(x)` returns two values `fk(x), fv(x)` used as the keys and values of the returned table.
> (`nil` values are ignored)
@@@]]

do

local function F_map2t(xs, f)
    local t = {}
    for i = 1, #xs do
        local k, v = f(xs[i])
        if k~=nil then rawset(t, k, v) end
    end
    return t
end
F.map2t = F_map2t

end

--[[@@@
```lua
F.mapi2t(xs, f)
```
> maps `f` to the indices and elements of `xs` and returns `{fk(1, xs[1])=fv(1, xs[1]), fk(2, xs[2])=fv(2, xs[2]), ...}`
> where `f(i, x)` returns two values `fk(i, x), fv(i, x)` used as the keys and values of the returned table.
> (`nil` values are ignored)
@@@]]

do

local function F_mapi2t(xs, f)
    local t = {}
    for i = 1, #xs do
        local k, v = f(i, xs[i])
        if k~=nil then rawset(t, k, v) end
    end
    return t
end
F.mapi2t = F_mapi2t

end

--[[@@@
```lua
F.mapt(t, f)
```
> maps `f` to the values of `t` and returns `{k1=f(t[k1]), k2=f(t[k2]), ...}`
> (`nil` values are ignored)
@@@]]

do

local function F_mapt(t, f)
    local t2 = {}
    for k, v in pairs(t) do t2[k] = f(v) end
    return t2
end
F.mapt = F_mapt

end

--[[@@@
```lua
F.mapk(t, f)
```
> maps `f` to the keys and values of `t` and returns `{k1=f(k1, t[k1]), k2=f(k2, t[k2]), ...}`
> (`nil` values are ignored)
@@@]]

do

local function F_mapk(t, f)
    local t2 = {}
    for k, v in pairs(t) do t2[k] = f(k, v) end
    return t2
end
F.mapk = F_mapk

end

--[[@@@
```lua
F.mapt2a(t, f)
```
> maps `f` to the values of `t` and returns the array `{f(t[k1]), f(t[k2]), ...}`
> (`nil` values are ignored)
@@@]]

do

local function F_mapt2a(t, f)
    local ys = {}
    for _, v in F_pairs(t) do ys[#ys+1] = f(v) end
    return ys
end
F.mapt2a = F_mapt2a

end

--[[@@@
```lua
F.mapk2a(t, f)
```
> maps `f` to the keys and the values of `t` and returns the array `{f(k1, t[k1]), f(k2, t[k2]), ...}`
> (`nil` values are ignored)
@@@]]

do

local function F_mapk2a(t, f)
    local ys = {}
    for k, v in F_pairs(t) do ys[#ys+1] = f(k, v) end
    return ys
end
F.mapk2a = F_mapk2a

end

--[[@@@
```lua
F.reverse(xs)
```
> reverses the order of a list
@@@]]

function F.reverse(xs)
    local ys = t_create(#xs)
    for i = #xs, 1, -1 do ys[#ys+1] = xs[i] end
    return ys
end

--[[@@@
```lua
F.transpose(xss)
```
> Transposes the rows and columns of its argument.
@@@]]

function F.transpose(xss)
    local N = #xss
    local M = max(t_unpack(F_map(xss, F_length)))
    local yss = t_create(M)
    for j = 1, M do
        local ys = t_create(N)
        for i = 1, N do ys[i] = xss[i][j] end
        yss[j] = ys
    end
    return yss
end

--[[@@@
```lua
F.update(t, f, k)
```
> Updates the value `x` at `k`. If `f(x)` is nil, the element is deleted. Otherwise the key `k` is bound to the value `f(x)`.
>
> **Warning**: in-place modification.
@@@]]

do

local function F_update(t, f, k)
    t[k] = f(t[k])
    return t
end
F.update = F_update

end

--[[@@@
```lua
F.updatek(t, f, k)
```
> Updates the value `x` at `k`. If `f(k, x)` is nil, the element is deleted. Otherwise the key `k` is bound to the value `f(k, x)`.
>
> **Warning**: in-place modification.
@@@]]

do

local function F_updatek(t, f, k)
    t[k] = f(k, t[k])
    return t
end
F.updatek = F_updatek

end

--[[------------------------------------------------------------------------@@@
## Table transversal
@@@]]

--[[@@@
```lua
F.foreach(xs, f)
```
> calls `f` with the elements of `xs` (`f(xi)` for `xi` in `xs`)
@@@]]

F_foreach = function(xs, f)
    for i = 1, #xs do f(xs[i]) end
end
F.foreach = F_foreach

--[[@@@
```lua
F.foreachi(xs, f)
```
> calls `f` with the indices and elements of `xs` (`f(i, xi)` for `xi` in `xs`)
@@@]]

function F.foreachi(xs, f)
    for i = 1, #xs do f(i, xs[i]) end
end

--[[@@@
```lua
F.foreacht(t, f)
```
> calls `f` with the values of `t` (`f(v)` for `v` in `t` such that `v = t[k]`)
@@@]]

function F.foreacht(t, f)
    for _, v in F_pairs(t) do f(v) end
end

--[[@@@
```lua
F.foreachk(t, f)
```
> calls `f` with the keys and values of `t` (`f(k, v)` for (`k`, `v`) in `t` such that `v = t[k]`)
@@@]]

function F.foreachk(t, f)
    for k, v in F_pairs(t) do f(k, v) end
end

--[[------------------------------------------------------------------------@@@
## Table reductions (folds)
@@@]]

--[[@@@
```lua
F.fold(xs, f, x)
```
> Left-associative fold of a list (`f(...f(f(x, xs[1]), xs[2]), ...)`).
@@@]]

do

local function F_fold(xs, fzx, z)
    for i = 1, #xs do
        z = fzx(z, xs[i])
    end
    return z
end
F.fold = F_fold

end

--[[@@@
```lua
F.foldi(xs, f, x)
```
> Left-associative fold of a list (`f(...f(f(x, 1, xs[1]), 2, xs[2]), ...)`).
@@@]]

do

local function F_foldi(xs, fzx, z)
    for i = 1, #xs do
        z = fzx(z, i, xs[i])
    end
    return z
end
F.foldi = F_foldi

end

--[[@@@
```lua
F.fold1(xs, f)
```
> Left-associative fold of a list, the initial value is `xs[1]`.
@@@]]

do

local function F_fold1(xs, fzx)
    local z = xs[1]
    for i = 2, #xs do
        z = fzx(z, xs[i])
    end
    return z
end
F.fold1 = F_fold1

end

--[[@@@
```lua
F.foldt(t, f, x)
```
> Left-associative fold of a table (in the order given by F.pairs).
@@@]]

do

local function F_foldt(t, fzx, z)
    for _, v in F_pairs(t) do
        z = fzx(z, v)
    end
    return z
end
F.foldt = F_foldt

end

--[[@@@
```lua
F.foldk(t, f, x)
```
> Left-associative fold of a table (in the order given by F.pairs).
@@@]]

do

local function F_foldk(t, fzx, z)
    for k, v in F_pairs(t) do
        z = fzx(z, k, v)
    end
    return z
end
F.foldk = F_foldk

end

--[[@@@
```lua
F.land(bs)
```
> Returns the conjunction of a container of booleans.
@@@]]

function F.land(bs)
    for i = 1, #bs do if not bs[i] then return false end end
    return true
end

--[[@@@
```lua
F.lor(bs)
```
> Returns the disjunction of a container of booleans.
@@@]]

function F.lor(bs)
    for i = 1, #bs do if bs[i] then return true end end
    return false
end

--[[@@@
```lua
F.any(xs, p)
```
> Determines whether any element of the structure satisfies the predicate.
@@@]]

do

local function F_any(xs, p)
    for i = 1, #xs do if p(xs[i]) then return true end end
    return false
end
F.any = F_any

end

--[[@@@
```lua
F.all(xs, p)
```
> Determines whether all elements of the structure satisfy the predicate.
@@@]]

do

local function F_all(xs, p)
    for i = 1, #xs do if not p(xs[i]) then return false end end
    return true
end
F.all = F_all

end

--[[@@@
```lua
F.sum(xs)
```
> Returns the sum of the numbers of a structure.
@@@]]

F_sum = function(xs)
    local s = 0
    for i = 1, #xs do s = s + xs[i] end
    return s
end
F.sum = F_sum

--[[@@@
```lua
F.product(xs)
```
> Returns the product of the numbers of a structure.
@@@]]

function F.product(xs)
    local p = 1
    for i = 1, #xs do p = p * xs[i] end
    return p
end

--[[@@@
```lua
F.maximum(xs, [comp_lt])
```
> The largest element of a non-empty structure, according to the optional comparison function.
@@@]]

function F.maximum(xs, comp_lt)
    if #xs == 0 then return nil end
    comp_lt = comp_lt or F_op_lt
    local xmax = xs[1]
    for i = 2, #xs do
        if not comp_lt(xs[i], xmax) then xmax = xs[i] end
    end
    return xmax
end

--[[@@@
```lua
F.minimum(xs, [comp_lt])
```
> The least element of a non-empty structure, according to the optional comparison function.
@@@]]

F_minimum = function(xs, comp_lt)
    if #xs == 0 then return nil end
    comp_lt = comp_lt or F_op_lt
    local min = xs[1]
    for i = 2, #xs do
        if comp_lt(xs[i], min) then min = xs[i] end
    end
    return min
end
F.minimum = F_minimum

--[[@@@
```lua
F.scan(xs, f, x)
```
> Similar to `fold` but returns a list of successive reduced values from the left.
@@@]]

do

local function F_scan(xs, fzx, z)
    local zs = {z}
    for i = 1, #xs do
        z = fzx(z, xs[i])
        zs[#zs+1] = z
    end
    return zs
end
F.scan = F_scan

end

--[[@@@
```lua
F.scan1(xs, f)
```
> Like `scan` but the initial value is `xs[1]`.
@@@]]

do

local function F_scan1(xs, fzx)
    local z = xs[1]
    local zs = {z}
    for i = 2, #xs do
        z = fzx(z, xs[i])
        zs[#zs+1] = z
    end
    return zs
end
F.scan1 = F_scan1

end

--[[@@@
```lua
F.concat_map(xs, f)
```
> Map a function over all the elements of a container and concatenate the resulting lists.
@@@]]

do

local function F_concat_map(xs, fx)
    return F_concat(F_map(xs, fx))
end
F.concat_map = F_concat_map

end

--[[------------------------------------------------------------------------@@@
## Zipping
@@@]]

--[[@@@
```lua
F.zip(xss, [f])
```
> `zip` takes a list of lists and returns a list of corresponding tuples.
@@@]]

F_zip = function(xss, f)
    local ns = F_minimum(F_map(xss, F_length))
    local yss = t_create(ns)
    if f then
        for i = 1, ns do
            local ys = F_map(xss, function(xs) return xs[i] end)
            yss[i] = f(t_unpack(ys))
        end
    else
        for i = 1, ns do
            local ys = F_map(xss, function(xs) return xs[i] end)
            yss[i] = ys
        end
    end
    return yss
end
F.zip = F_zip

--[[@@@
```lua
F.unzip(xss)
```
> Transforms a list of n-tuples into n lists
@@@]]

function F.unzip(xss)
    return t_unpack(F_zip(xss))
end

--[[@@@
```lua
F.zip_with(xss, f)
```
> `zip_with` generalises `zip` by zipping with the function given as the first argument, instead of a tupling function.
@@@]]

F.zip_with = F_zip

--[[------------------------------------------------------------------------@@@
## Cartesian product
@@@]]

--[[@@@
```lua
F.cross(xss, [f])
```
> `cross` takes a list of lists and returns the Cartesian product of these lists.
@@@]]

local function F_cross(xss, f)
    f = f or t_pack
    local ts = t_create(F_map(xss, F.op.len):product())
    local function rec(i, t)
        if i <= #xss then
            local xs = xss[i]
            for j = 1, #xs do
                t[i] = xs[j]
                rec(i+1, t)
            end
        else
            ts[#ts+1] = f(t_unpack(t))
        end
    end
    rec(1, t_create(#xss))
    return ts
end
F.cross = F_cross

--[[@@@
```lua
F.cross_with(xss, f)
```
> `cross_with` generalises `cross` by crossing with the function given as the first argument, instead of a tupling function.
@@@]]

F.cross_with = F_cross

--[[------------------------------------------------------------------------@@@
## Set operations
@@@]]

--[[@@@
```lua
F.nub(xs, [comp_eq])
```
> Removes duplicate elements from a list. In particular, it keeps only the first occurrence of each element, according to the optional comp_eq function.
@@@]]

function F.nub(xs, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local ys = t_create(#xs)
    for i = 1, #xs do
        local x = xs[i]
        local found = false
        for j = 1, #ys do
            if comp_eq(x, ys[j]) then found = true; break end
        end
        if not found then ys[#ys+1] = x end
    end
    return ys
end

--[[@@@
```lua
F.delete(xs, x, [comp_eq])
```
> Removes the first occurrence of x from its list argument, according to the optional comp_eq function.
@@@]]

do

function F.delete(xs, x, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local ys = t_create(#xs)
    local i = 1
    while i <= #xs and not comp_eq(xs[i], x) do i = i+1 end
    t_move(xs, 1, i-1, 1, ys)
    t_move(xs, i+1, #xs, #ys+1, ys)
    return ys
end

end

--[[@@@
```lua
F.difference(xs, ys, [comp_eq])
```
> Returns the list difference. In `difference(xs, ys)`{.lua} the first occurrence of each element of ys in turn (if any) has been removed from xs, according to the optional comp_eq function.
@@@]]

function F.difference(xs, ys, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local zs = t_create(#xs)
    ys = {t_unpack(ys)}
    for i = 1, #xs do
        local x = xs[i]
        local found = false
        for j = 1, #ys do
            if comp_eq(ys[j], x) then
                found = true
                t_remove(ys, j)
                break
            end
        end
        if not found then zs[#zs+1] = x end
    end
    return zs
end

--[[@@@
```lua
F.union(xs, ys, [comp_eq])
```
> Returns the list union of the two lists. Duplicates, and elements of the first list, are removed from the the second list, but if the first list contains duplicates, so will the result, according to the optional comp_eq function.
@@@]]

function F.union(xs, ys, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local zs = {t_unpack(xs)}
    for i = 1, #ys do
        local y = ys[i]
        local found = false
        for j = 1, #zs do
            if comp_eq(y, zs[j]) then found = true; break end
        end
        if not found then zs[#zs+1] = y end
    end
    return zs
end

--[[@@@
```lua
F.intersection(xs, ys, [comp_eq])
```
> Returns the list intersection of two lists. If the first list contains duplicates, so will the result, according to the optional comp_eq function.
@@@]]

function F.intersection(xs, ys, comp_eq)
    comp_eq = comp_eq or F_op_eq
    local zs = {}
    for i = 1, #xs do
        local x = xs[i]
        local found = false
        for j = 1, #ys do
            if comp_eq(x, ys[j]) then found = true; break end
        end
        if found then zs[#zs+1] = x end
    end
    return zs
end

--[[------------------------------------------------------------------------@@@
## Table operations
@@@]]

--[[@@@
```lua
F.merge(ts)
F.table_union(ts)
```
> Right-biased union of tables.
@@@]]

F_merge = function(ts)
    local u = {}
    for i = 1, #ts do
        for k, v in pairs(ts[i]) do u[k] = v end
    end
    return u
end
F.merge = F_merge

F.table_union = F_merge

--[[@@@
```lua
F.merge_with(f, ts)
F.table_union_with(f, ts)
```
> Right-biased union of tables with a combining function.
@@@]]

do

local function F_merge_with(f, ts)
    local u = {}
    for i = 1, #ts do
        for k, v in pairs(ts[i]) do
            local uk = u[k]
            if uk == nil then
                u[k] = v
            else
                u[k] = f(u[k], v)
            end
        end
    end
    return u
end
F.merge_with = F_merge_with

F.table_union_with = F_merge_with

end

--[[@@@
```lua
F.merge_with_key(ts, f)
F.table_union_with_key(ts, f)
```
> Right-biased union of tables with a combining function.
@@@]]

do

local function F_merge_with_key(ts, f)
    local u = {}
    for i = 1, #ts do
        for k, v in pairs(ts[i]) do
            local uk = u[k]
            if uk == nil then
                u[k] = v
            else
                u[k] = f(k, u[k], v)
            end
        end
    end
    return u
end
F.merge_with_key = F_merge_with_key

F.table_union_with_key = F_merge_with_key

end

--[[@@@
```lua
F.table_difference(t1, t2)
```
> Difference of two maps. Return elements of the first map not existing in the second map.
@@@]]

function F.table_difference(t1, t2)
    local t = {}
    for k, v in pairs(t1) do if t2[k] == nil then t[k] = v end end
    return t
end

--[[@@@
```lua
F.table_difference_with(f, t1, t2)
```
> Difference with a combining function. When two equal keys are encountered, the combining function is applied to the values of these keys.
@@@]]

do

local function F_table_difference_with(f, t1, t2)
    local t = {}
    for k, v1 in pairs(t1) do
        local v2 = t2[k]
        if v2 == nil then
            t[k] = v1
        else
            t[k] = f(v1, v2)
        end
    end
    return t
end
F.table_difference_with = F_table_difference_with

end

--[[@@@
```lua
F.table_difference_with_key(t1, t2, f)
```
> Union with a combining function.
@@@]]

do

local function F_table_difference_with_key(t1, t2, f)
    local t = {}
    for k, v1 in pairs(t1) do
        local v2 = t2[k]
        if v2 == nil then
            t[k] = v1
        else
            t[k] = f(k, v1, v2)
        end
    end
    return t
end
F.table_difference_with_key = F_table_difference_with_key

end

--[[@@@
```lua
F.table_intersection(t1, t2)
```
> Intersection of two maps. Return data in the first map for the keys existing in both maps.
@@@]]

function F.table_intersection(t1, t2)
    local t = {}
    for k, v in pairs(t1) do if t2[k] ~= nil then t[k] = v end end
    return t
end

--[[@@@
```lua
F.table_intersection_with(t1, t2, f)
```
> Difference with a combining function. When two equal keys are encountered, the combining function is applied to the values of these keys.
@@@]]

do

local function F_table_intersection_with(t1, t2, f)
    local t = {}
    for k, v1 in pairs(t1) do
        local v2 = t2[k]
        if v2 ~= nil then
            t[k] = f(v1, v2)
        end
    end
    return t
end
F.table_intersection_with = F_table_intersection_with

end

--[[@@@
```lua
F.table_intersection_with_key(t1, t2, f)
```
> Union with a combining function.
@@@]]

do

local function F_table_intersection_with_key(t1, t2, f)
    local t = {}
    for k, v1 in pairs(t1) do
        local v2 = t2[k]
        if v2 ~= nil then
            t[k] = f(k, v1, v2)
        end
    end
    return t
end
F.table_intersection_with_key = F_table_intersection_with_key

end

--[[@@@
```lua
F.disjoint(t1, t2)
```
> Check the intersection of two maps is empty.
@@@]]

function F.disjoint(t1, t2)
    for k, _ in pairs(t1) do if t2[k] ~= nil then return false end end
    return true
end

--[[@@@
```lua
F.table_compose(t1, t2)
```
> Relate the keys of one map to the values of the other, by using the values of the former as keys for lookups in the latter.
@@@]]

function F.table_compose(t1, t2)
    local t = {}
    for k2, v2 in pairs(t2) do
        local v1 = t1[v2]
        t[k2] = v1
    end
    return t
end

--[[@@@
```lua
F.Nil
```
> `F.Nil` is a singleton used to represent `nil` (see `F.patch`)
@@@]]
Nil = setmetatable({}, {
    __name = "Nil",
    __call = function(_) return nil end,
    __tostring = function(_) return "Nil" end,
})
F.Nil = Nil

--[[@@@
```lua
F.patch(t1, t2)
```
> returns a copy of `t1` where some fields are replaced by values from `t2`.
Keys not found in `t2` are not modified.
If `t2` contains `F.Nil` then the corresponding key is removed from `t1`.
Unmodified subtrees are not cloned but returned as is (common subtrees are shared).
@@@]]

do

local function F_patch(t1, t2)
    if t2 == nil then return t1 end -- value not patched
    if t2 == Nil then return nil end -- remove t1
    if type(t1) ~= "table" then return t2 end -- replace a scalar field by a scalar or a table
    if type(t2) ~= "table" then return t2 end -- a scalar replaces a scalar or a table
    local t = {}
    -- patch fields from t1 with values from t2
    for k, v1 in pairs(t1) do
        local v2 = t2[k]
        t[k] = F_patch(v1, v2)
    end
    -- add new values from t2
    for k, v2 in pairs(t2) do
        local v1 = t1[k]
        if v1 == nil then
            t[k] = v2
        end
    end
    return t
end

F.patch = F_patch

end

--[[------------------------------------------------------------------------@@@
## Ordered lists
@@@]]

--[[@@@
```lua
F.sort(xs, [comp_lt])
```
> Sorts xs from lowest to highest, according to the optional comp_lt function.
@@@]]

function F.sort(xs, comp_lt)
    local ys = t_move(xs, 1, #xs, 1, {})
    t_sort(ys, comp_lt)
    return ys
end

--[[@@@
```lua
F.sort_on(xs, f, [comp_lt])
```
> Sorts a list by comparing the results of a key function applied to each element, according to the optional comp_lt function.
@@@]]

do

local function F_sort_on(xs, f, comp_lt)
    comp_lt = comp_lt or F_op_lt
    local ys = t_create(#xs)
    for i = 1, #xs do ys[i] = {f(xs[i]), xs[i]} end
    t_sort(ys, function(a, b) return comp_lt(a[1], b[1]) end)
    local zs = t_create(#xs)
    for i = 1, #ys do zs[i] = ys[i][2] end
    return zs
end
F.sort_on = F_sort_on

end

--[[@@@
```lua
F.insert(xs, x, [comp_lt])
```
> Inserts the element into the list at the first position where it is less than or equal to the next element, according to the optional comp_lt function.
@@@]]

function F.insert(xs, x, comp_lt)
    comp_lt = comp_lt or F_op_lt
    local ys = t_create(#xs+1)
    local i = 1
    while i <= #xs and not comp_lt(x, xs[i]) do i = i+1 end
    t_move(xs, 1, i-1, 1, ys)
    ys[#ys+1] = x
    t_move(xs, i, #xs, #ys+1, ys)
    return ys
end

--[[------------------------------------------------------------------------@@@
## Miscellaneous functions
@@@]]

--[[@@@
```lua
F.subsequences(xs)
```
> Returns the list of all subsequences of the argument.
@@@]]

do

local function F_subsequences(xs)
    if F_null(xs) then return {{}} end
    local inits = F_subsequences(F_init(xs))
    local last = F_last(xs)
    return F_concat { inits, F_map(inits, function(seq) return F_concat{seq, {last}} end) }
end
F.subsequences = F_subsequences

end

--[[@@@
```lua
F.permutations(xs)
```
> Returns the list of all permutations of the argument.
@@@]]

local function fact(n)
    local p = 1
    for i = 2, n do p = p * i end
    return p
end

F_permutations = function(xs)
    local perms = t_create(fact(#xs))
    local n = #xs
    xs = t_move(xs, 1, #xs, 1, {})
    local function permute(k)
        if k > n then perms[#perms+1] = t_move(xs, 1, #xs, 1, {})
        else
            for i = k, n do
                xs[k], xs[i] = xs[i], xs[k]
                permute(k+1)
                xs[k], xs[i] = xs[i], xs[k]
            end
        end
    end
    permute(1)
    return perms
end
F.permutations = F_permutations

--[[------------------------------------------------------------------------@@@
## Functions on strings
@@@]]

--[[@@@
```lua
string.chars(s, i, j)
s:chars(i, j)
```
> Returns the list of characters of a string between indices i and j, or the whole string if i and j are not provided.
@@@]]

s_chars = function(s, i, j)
    return F_map(s_bytes(s, i, j), s_char)
end
string.chars = s_chars

--[[@@@
```lua
string.bytes(s, i, j)
s:bytes(i, j)
```
> Returns the list of byte codes of a string between indices i and j, or the whole string if i and j are not provided.
@@@]]

s_bytes = function(s, i, j)
    return {s_byte(s, i or 1, j or -1)}
end
string.bytes = s_bytes

--[[@@@
```lua
string.head(s)
s:head()
```
> Extract the first element of a string.
@@@]]

s_head = function(s)
    if #s == 0 then return nil end
    return s_sub(s, 1, 1)
end
string.head = s_head

--[[@@@
```lua
sting.last(s)
s:last()
```
> Extract the last element of a string.
@@@]]

s_last = function(s)
    if #s == 0 then return nil end
    return s_sub(s, -1)
end
string.last = s_last

--[[@@@
```lua
string.tail(s)
s:tail()
```
> Extract the elements after the head of a string
@@@]]

s_tail = function(s)
    if #s == 0 then return nil end
    return s_sub(s, 2)
end
string.tail = s_tail

--[[@@@
```lua
string.init(s)
s:init()
```
> Return all the elements of a string except the last one.
@@@]]

s_init = function(s)
    if #s == 0 then return nil end
    return s_sub(s, 1, -2)
end
string.init = s_init

--[[@@@
```lua
string.uncons(s)
s:uncons()
```
> Decompose a string into its head and tail.
@@@]]

function string.uncons(s)
    return s_head(s), s_tail(s)
end

--[[@@@
```lua
string.null(s)
s:null()
```
> Test whether the string is empty.
@@@]]

function string.null(s)
    return #s == 0
end

--[[@@@
```lua
string.length(s)
s:length()
```
> Returns the length of a string.
@@@]]

function string.length(s)
    return #s
end

--[[@@@
```lua
string.intersperse(c, s)
c:intersperse(s)
```
> Intersperses a element c between the elements of s.
@@@]]

function string.intersperse(c, s)
    if #s < 2 then return s end
    local cs = t_create(#s*2)
    for i = 1, #s-1 do
        cs[#cs+1] = s_sub(s, i, i)
        cs[#cs+1] = c
    end
    cs[#cs+1] = s_sub(s, -1)
    return t_concat(cs)
end

--[[@@@
```lua
string.intercalate(s, ss)
s:intercalate(ss)
```
> Inserts the string s in between the strings in ss and concatenates the result.
@@@]]

function string.intercalate(s, ss)
    return t_concat(ss, s)
end

--[[@@@
```lua
string.subsequences(s)
s:subsequences()
```
> Returns the list of all subsequences of the argument.
@@@]]

local function s_subsequences(s)
    if s=="" then return {""} end
    local inits = s_subsequences(s_init(s))
    local last = s_last(s)
    return F_concat { inits, F_map(inits, function(seq) return seq..last end) }
end
string.subsequences = s_subsequences

--[[@@@
```lua
string.permutations(s)
s:permutations()
```
> Returns the list of all permutations of the argument.
@@@]]

function string.permutations(s)
    return F_map(F_permutations(s_chars(s)), t_concat)
end

--[[@@@
```lua
string.take(s, n)
s:take(n)
```
> Returns the prefix of s of length n.
@@@]]

s_take = function(s, n)
    if n <= 0 then return "" end
    return s_sub(s, 1, n)
end
string.take = s_take

--[[@@@
```lua
string.drop(s, n)
s:drop(n)
```
> Returns the suffix of s after the first n elements.
@@@]]

s_drop = function(s, n)
    if n <= 0 then return s end
    return s_sub(s, n+1)
end
string.drop = s_drop

--[[@@@
```lua
string.split_at(s, n)
s:split_at(n)
```
> Returns a tuple where first element is s prefix of length n and second element is the remainder of the string.
@@@]]

function string.split_at(s, n)
    return s_take(s, n), s_drop(s, n)
end

--[[@@@
```lua
string.take_while(s, p)
s:take_while(p)
```
> Returns the longest prefix (possibly empty) of s of elements that satisfy p.
@@@]]

function string.take_while(s, p)
    return t_concat(F_take_while(p, s_chars(s)))
end

--[[@@@
```lua
string.drop_while(s, p)
s:drop_while(p)
```
> Returns the suffix remaining after `s:take_while(p)`{.lua}.
@@@]]

function string.drop_while(s, p)
    return t_concat(F_drop_while(s_chars(s), p))
end

--[[@@@
```lua
string.drop_while_end(s, p)
s:drop_while_end(p)
```
> Drops the largest suffix of a string in which the given predicate holds for all elements.
@@@]]

function string.drop_while_end(s, p)
    return t_concat(F_drop_while_end(s_chars(s), p))
end

--[[@@@
```lua
string.strip_prefix(s, prefix)
s:strip_prefix(prefix)
```
> Drops the given prefix from a string.
@@@]]

function string.strip_prefix(s, prefix)
    local n = #prefix
    if s_sub(s, 1, n) == prefix then return s_sub(s, n+1) end
    return nil
end

--[[@@@
```lua
string.strip_suffix(s, suffix)
s:strip_suffix(suffix)
```
> Drops the given suffix from a string.
@@@]]

function string.strip_suffix(s, suffix)
    local n = #suffix
    if s_sub(s, #s-n+1) == suffix then return s_sub(s, 1, #s-n) end
    return nil
end

--[[@@@
```lua
string.inits(s)
s:inits()
```
> Returns all initial segments of the argument, shortest first.
@@@]]

function string.inits(s)
    local ss = t_create(#s+1)
    for i = 0, #s do
        ss[#ss+1] = s_sub(s, 1, i)
    end
    return ss
end

--[[@@@
```lua
string.tails(s)
s:tails()
```
> Returns all final segments of the argument, longest first.
@@@]]

function string.tails(s)
    local ss = t_create(#s+1)
    for i = 1, #s+1 do
        ss[#ss+1] = s_sub(s, i)
    end
    return ss
end

--[[@@@
```lua
string.is_prefix_of(prefix, s)
prefix:is_prefix_of(s)
```
> Returns `true` iff the first string is a prefix of the second.
@@@]]

function string.is_prefix_of(prefix, s)
    return s_sub(s, 1, #prefix) == prefix
end

--[[@@@
```lua
string.has_prefix(s, prefix)
s:has_prefix(prefix)
```
> Returns `true` iff the second string is a prefix of the first.
@@@]]

function string.has_prefix(s, prefix)
    return s_sub(s, 1, #prefix) == prefix
end

--[[@@@
```lua
string.is_suffix_of(suffix, s)
suffix:is_suffix_of(s)
```
> Returns `true` iff the first string is a suffix of the second.
@@@]]

function string.is_suffix_of(suffix, s)
    return s_sub(s, #s-#suffix+1) == suffix
end

--[[@@@
```lua
string.has_suffix(s, suffix)
s:has_suffix(suffix)
```
> Returns `true` iff the second string is a suffix of the first.
@@@]]

function string.has_suffix(s, suffix)
    return s_sub(s, #s-#suffix+1) == suffix
end

--[[@@@
```lua
string.is_infix_of(infix, s)
infix:is_infix_of(s)
```
> Returns `true` iff the first string is contained, wholly and intact, anywhere within the second.
@@@]]

function string.is_infix_of(infix, s)
    return s_find(s, infix) ~= nil
end

--[[@@@
```lua
string.has_infix(s, infix)
s:has_infix(infix)
```
> Returns `true` iff the second string is contained, wholly and intact, anywhere within the first.
@@@]]

function string.has_infix(s, infix)
    return s_find(s, infix) ~= nil
end

--[[@@@
```lua
string.matches(s, pattern, [init])
s:matches(pattern, [init])
```
> Returns the list of the captures from `pattern` by iterating on `string.gmatch`.
  If `pattern` defines two or more captures, the result is a list of list of captures.
@@@]]

function string.matches(s, pattern, init)
    local iterator = s_gmatch(s, pattern, init)
    local ms = {}
    while true do
        local xs = {iterator()}
        if #xs == 0 then return ms end
        ms[#ms+1] = #xs==1 and xs[1] or xs
    end
end

--[[@@@
```lua
string.split(s, sep, maxsplit, plain)
s:split(sep, maxsplit, plain)
```
> Splits a string `s` around the separator `sep`. `maxsplit` is the maximal number of separators. If `plain` is true then the separator is a plain string instead of a Lua string pattern.
@@@]]

s_split = function(s, sep, maxsplit, plain)
    assert(sep and sep ~= "", "string.split: the separator can not be empty")
    maxsplit = maxsplit or (1/0)
    local items = {}
    if #s > 0 then
        local init = 1
        for _ = 1, maxsplit do
            local m, n = s_find(s, sep, init, plain)
            if m and m <= n then
                t_insert(items, s_sub(s, init, m-1))
                init = n + 1
            else
                break
            end
        end
        t_insert(items, s_sub(s, init))
    end
    return items
end
string.split = s_split

--[[@@@
```lua
string.lines(s)
s:lines()
```
> Splits the argument into a list of lines stripped of their terminating `\n` characters.
@@@]]

function string.lines(s)
    local lines = s_split(s, '\r?\n\r?')
    if lines[#lines] == "" and s_match(s, '\r?\n\r?$') then t_remove(lines) end
    return lines
end

--[[@@@
```lua
string.words(s)
s:words()
```
> Breaks a string up into a list of words, which were delimited by white space.
@@@]]

function string.words(s)
    local words = s_split(s, '%s+')
    if words[1] == "" and s_match(s, '^%s+') then t_remove(words, 1) end
    if words[#words] == "" and s_match(s, '%s+$') then t_remove(words) end
    return words
end

--[[@@@
```lua
F.unlines(xs)
xs:unlines()
```
> Appends a `\n` character to each input string, then concatenates the results.
@@@]]

function F.unlines(xs)
    local s = t_create(#xs*2)
    for i = 1, #xs do
        s[#s+1] = xs[i]
        s[#s+1] = "\n"
    end
    return t_concat(s)
end

--[[@@@
```lua
string.unwords(xs)
xs:unwords()
```
> Joins words with separating spaces.
@@@]]

function F.unwords(xs)
    return t_concat(xs, " ")
end

--[[@@@
```lua
string.ltrim(s)
s:ltrim()
```
> Removes heading spaces
@@@]]

function string.ltrim(s)
    return (s_match(s, "^%s*(.*)"))
end

--[[@@@
```lua
string.rtrim(s)
s:rtrim()
```
> Removes trailing spaces
@@@]]

function string.rtrim(s)
    return (s_match(s, "(.-)%s*$"))
end

--[[@@@
```lua
string.trim(s)
s:trim()
```
> Removes heading and trailing spaces
@@@]]

function string.trim(s)
    return (s_match(s, "^%s*(.-)%s*$"))
end

--[[@@@
```lua
string.ljust(s, w, [c])
s:ljust(w)
```
> Left-justify `s` by appending spaces (or the character `c`).
  The result is at least `w` byte long. `s` is not truncated.
@@@]]

function string.ljust(s, w, c)
    return s .. s_rep(c or " ", w-#s)
end

--[[@@@
```lua
string.rjust(s, w, [c])
s:rjust(w)
```
> Right-justify `s` by prepending spaces (or the character `c`).
  The result is at least `w` byte long. `s` is not truncated.
@@@]]

function string.rjust(s, w, c)
    return s_rep(c or " ", w-#s) .. s
end

--[[@@@
```lua
string.center(s, w)
s:center(w)
```
> Center `s` by appending and prepending spaces (or the character `c`).
  The result is at least `w` byte long. `s` is not truncated.
@@@]]

function string.center(s, w, c)
    c = c or " "
    local l = (w-#s)//2
    local r = (w-#s)-l
    return s_rep(c, l) .. s .. s_rep(c, r)
end

--[[@@@
```lua
string.cap(s)
s:cap()
```
> Capitalizes a string. The first character is upper case, other are lower case.
@@@]]

s_cap = function(s)
    return s_upper(s_sub(s, 1, 1)) .. s_lower(s_sub(s, 2))
end
string.cap = s_cap

--[[------------------------------------------------------------------------@@@
## Identifier formatting
@@@]]

local function split_identifier(...)
    local words = {}
    local function add_word(name)
        -- an upper case letter starts a new word
        name = s_gsub(tostring(name), "([^%u])(%u)", "%1_%2")
        -- split words
        for w in s_gmatch(name, "%w+") do words[#words+1] = w end
    end
    F_foreach(F_flatten{...}, add_word)
    return words
end

--[[@@@
```lua
string.lower_snake_case(s)              -- e.g.: hello_world
string.upper_snake_case(s)              -- e.g.: HELLO_WORLD
string.lower_camel_case(s)              -- e.g.: helloWorld
string.upper_camel_case(s)              -- e.g.: HelloWorld
string.dotted_lower_snake_case(s)       -- e.g.: hello.world
string.dotted_upper_snake_case(s)       -- e.g.: HELLO.WORLD

F.lower_snake_case(s)                   -- e.g.: hello_world
F.upper_snake_case(s)                   -- e.g.: HELLO_WORLD
F.lower_camel_case(s)                   -- e.g.: helloWorld
F.upper_camel_case(s)                   -- e.g.: HelloWorld
F.dotted_lower_snake_case(s)            -- e.g.: hello.world
F.dotted_upper_snake_case(s)            -- e.g.: HELLO.WORLD

s:lower_snake_case()                    -- e.g.: hello_world
s:upper_snake_case()                    -- e.g.: HELLO_WORLD
s:lower_camel_case()                    -- e.g.: helloWorld
s:upper_camel_case()                    -- e.g.: HelloWorld
s:dotted_lower_snake_case()             -- e.g.: hello.world
s:dotted_upper_snake_case()             -- e.g.: HELLO.WORLD
```
> Convert an identifier using some wellknown naming conventions.
  `s` can be a string or a list of strings.
@@@]]

function string.lower_snake_case(...)
    return t_concat(F_map(split_identifier(...), s_lower), "_")
end

function string.upper_snake_case(...)
    return t_concat(F_map(split_identifier(...), s_upper), "_")
end

function string.lower_camel_case(...)
    return (s_gsub(t_concat(F_map(split_identifier(...), s_cap)), "^%w", s_lower))
end

function string.upper_camel_case(...)
    return t_concat(F_map(split_identifier(...), s_cap))
end

function string.dotted_lower_snake_case(...)
    return t_concat(F_map(split_identifier(...), s_lower), ".")
end

function string.dotted_upper_snake_case(...)
    return t_concat(F_map(split_identifier(...), s_upper), ".")
end

F.lower_snake_case = string.lower_snake_case

F.upper_snake_case = string.upper_snake_case

F.lower_camel_case = string.lower_camel_case

F.upper_camel_case = string.upper_camel_case

F.dotted_lower_snake_case = string.dotted_lower_snake_case

F.dotted_upper_snake_case = string.dotted_upper_snake_case

--[[------------------------------------------------------------------------@@@
## String evaluation
@@@]]

--[[@@@
```lua
string.read(s)
s:read()
```
> Convert s to a Lua value (like `F.read`)
@@@]]

string.read = F.read

--[[------------------------------------------------------------------------@@@
## String interpolation
@@@]]

--[[@@@
```lua
F.I(t)
```
> returns a string interpolator that replaces `$(...)` with
> the value of `...` in the environment defined by the table `t`.
> An interpolator can be given another table
> to build a new interpolator with new values.
>
> The mod operator (`%`) produces a new interpolator with a custom pattern.
> E.g. `F.I % "@[]"` is an interpolator that replaces `@[...]` with
> the value of `...`.
@@@]]

do

local interpolator_mt = {}

function interpolator_mt:__mod(pattern)
    assert(type(pattern)=="string" and #pattern>=3, "string with at least 3 chars expected")
    return setmetatable({
        pattern = s_gsub(pattern, "^(.+)(.)(.)$", "%1(%%b%2%3)"),
        env = self.env,
    }, interpolator_mt)
end

local function chain(self, new_env)
    return setmetatable({
        pattern = self.pattern,
        env = setmetatable({}, {
            __index = function(_, k)
                local v = new_env[k]
                if v ~= nil then return v end
                return self.env and self.env[k]
            end
        })
    }, interpolator_mt)
end

local function interpolate(self, s)
    return (s_gsub(s, self.pattern, function(x)
        local y = ((assert(load("return "..s_sub(x, 2, -2), nil, "t", self.env)))())
        if type(y) == "table" or type(y) == "userdata" then
            y = tostring(y)
        end
        return y
    end))
end

function interpolator_mt:__call(s)
    if type(s) == "string" then return interpolate(self, s) end
    if type(s) == "table" then return chain(self, s) end
    error "An interpolator expects a table or a string"
end

F.I = setmetatable({env=nil}, interpolator_mt) % "%$()"

end

--[[------------------------------------------------------------------------@@@
## Random array access

@@@]]

--[[@@@
```lua
F.choose(xs, prng)
F.choose(xs)    -- using the global PRNG
xs:choose(prng)
xs:choose()     -- using the global PRNG
```
> returns a random item from `xs`
@@@]]

function F.choose(xs, prng)
    if prng then
        return prng:choose(xs)
    else
        return require "crypt".choose(xs)
    end
end

--[[@@@
```lua
F.shuffle(xs, prng)
F.shuffle(xs)   -- using the global PRNG
xs:shuffle(prng)
xs:shuffle()    -- using the global PRNG
```
> returns a shuffled copy of `xs`
@@@]]

function F.shuffle(xs, prng)
    if prng then
        return prng:shuffle(xs)
    else
        return require "crypt".shuffle(xs)
    end
end

--[[------------------------------------------------------------------------@@@
## Schema-based table validation

This function validates the content of a table agains a schema.

A schema is a Lua table with the same structure that the input tables,
the values being replaced with values of the expected type.

| Expected type     | Specification                                                     | Exemple                   |
| ----------------- | ----------------------------------------------------------------- | ------------------------- |
| Boolean           | any boolean                                                       | `true`                    |
| Number            | any number                                                        | `0`                       |
| String            | any string                                                        | `"str"`                   |
| Array             | a table with one element (type of the array items)                | `{ "str" }`               |
| Structure         | a table with keys (names) and values (types)                      | `{ x=0, y=0 }`            |
| Enumerated type   | a list with the `"enum"` keyword and the list of values           | `{ "enum", "on", "off" }` |
| Interval          | a list with the `"range"` keyword and the min and max values      | `{ "range", -10, 10 }`    |
| Union             | a list with the `"union"` keyword and the list of accepted types  | `{ "union", 0, "str" }`   |
| Option            | a list with the `"option"` keyword and the optional type          | `{ "option", "str" }`     |
| Any value         | a list with the `"any"` keyword                                   | `{ "any" }`               |

The optional types can be combined with other types. E.g.: `{ "option", "range", -10, 10 }`.

@@@]]

--[[@@@
```lua
F.validate(schema, input, [options])
```
> returns `true` if `input` is validated by `schema`. Otherwise it returns `false`
> and a list of failures.
>
> | Options           | Description                                               | Default value |
> | ----------------- | --------------------------------------------------------- | ------------- |
> | `options.strict`  | Strict validation (unspecified fields are not allowed)    | `true`        |
@@@]]

function F.validate(schema, input, options)

    options = options or {}
    local strict = options.strict == nil or options.strict

    local function mkpath(path, k)
        if type(k) == "string" and k:match "^[%w_]+$" then
            return (path and (path..".") or "")..k
        end
        k = ("[%q]"):format(k)
        return (path or "")..k
    end

    local function q(x)
        return ("%q"):format(x)
    end

    local function walk(t, v, path, errs)

        -- detect missing fields (if not optional)
        if v == nil then
            if type(t) ~= "table" or t[1] ~= "option" then
                errs[#errs+1] = ("%s: missing field"):format(path)
            end
            return
        end

        if type(t) == "table" and t[1] == "option" then
            t = F.tail(t)
            if #t == 1 then t = t[1] end ---@diagnostic disable-line: need-check-nil
        end

        -- check atomic types (booleans, numbers and strings)
        if type(t) ~= "table" then
            if type(v) ~= type(t) then
                errs[#errs+1] = ("%s: %s expected"):format(path, type(t))
            end
            return
        end

        -- check any type
        if t[1] == "any" then
            return
        end

        -- check ranges
        if t[1] == "range" then
            local vmin, vmax = t[2], t[3]
            if type(vmin) ~= type(vmax) then
                errs[#errs+1] = ("%s: range type mismatch [%s, %s]"):format(path, type(vmin), type(vmax))
            elseif type(v) ~= type(vmin) then
                errs[#errs+1] = ("%s: %s expected"):format(path, type(vmin))
            elseif v < vmin or v > vmax then
                errs[#errs+1] = ("%s: shall be in [%q, %q]"):format(path, vmin, vmax)
            end
            return
        end

        -- check enumerations
        if t[1] == "enum" then
            local vs = F.tail(t)
            for _, vi in pairs(vs) do
                if v == vi then return end
            end
            errs[#errs+1] = ("%s: shall be %s"):format(path, F.str(F.map(vs, q), ", ", " or "))
            return
        end

        -- check unions
        if t[1] == "union" then
            local ts = F.tail(t)
            for _, ti in pairs(ts) do
                local l_errs = {}
                walk(ti, v, path, l_errs)
                if #l_errs == 0 then return end
            end
            errs[#errs+1] = ("%s: shall be %s"):format(path, F.show(ts))
            return
        end

        -- check array
        if t[1] ~= nil then
            if type(v) ~= "table" then
                errs[#errs+1] = ("%s: shall be an array"):format(path)
                return
            end
            for i, vi in ipairs(v) do
                walk(t[1], vi, mkpath(path, i), errs)
            end
            return
        end

        -- check table
        if type(v) ~= "table" then
            errs[#errs+1] = ("%s: shall be a table"):format(path)
            return
        end
        if strict then
            for ki in F.pairs(v) do
                if rawget(t, ki) == nil then
                    errs[#errs+1] = ("%s: unexpected field"):format(mkpath(path, ki))
                end
            end
        end
        for ki, ti in F.pairs(t) do
            walk(ti, rawget(v, ki), mkpath(path, ki), errs)
        end

    end

    local errs = F{}
    walk(schema, input, nil, errs)
    return #errs == 0, errs

end

-------------------------------------------------------------------------------
-- module
-------------------------------------------------------------------------------

return setmetatable(F, {
    __call = function(_, t) return wrap(t) end,
})
