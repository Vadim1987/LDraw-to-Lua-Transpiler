-- LDraw tree traversal runtime. The compy.ldraw table is the
-- shared environment of all transpiled chunks. Every callback
-- the chunks invoke -- placement, BFC, meta, geometry -- is
-- provided by the active pass via the table's __index. This
-- file holds only what is shared across passes: the namespace,
-- frame math, and a BFC default table that passes can copy.

-- Compy gives every program its compy namespace, with the
-- platform's input, terminal and graphics in it; the runtime
-- adds to it and does not replace it
compy.ldraw = { }

-- Parts membership. Filled by detect_parts at startup; used
-- by pick to mark a sub-chunk as a selectable Part.

compy.ldraw.parts = { }

-- A do-nothing callback used by any pass that wants to silence
-- a particular DSL hook.

function ignore()
  
end

-- Load filename in a private env and return that env as a
-- table. The returned table is the chunk's _G. General-purpose
-- helper for any caller that wants a chunk's bindings.

function loadtable(filename)
  local env = { }
  local chunk = assert(loadfile(filename))
  setfenv(chunk, env)
  chunk()
  return env
end

-- Frame composition helpers. Pure math, used by placement
-- callbacks of every pass.

-- Translate (x, y, z) by m, then accumulate t.

function compy.ldraw.step_t(m, t, x, y, z)
  local s = Vec.d3(x, y, z):tr(m)
  s:acc(t)
  return s
end

-- Build the matrix of orthogonal base i.

function compy.ldraw.orthogonal_m(i)
  return Mat.unit(3):orthogonal3(i)
end

-- Build the twist matrix for parameters (a, c).

function compy.ldraw.twist_m(a, c)
  return Mat:new({
    Vec.d3(a, 0, -c),
    Vec.d3(0, 1, 0),
    Vec.d3(c, 0, a)
  })
end

-- Build the matrix of a rotation from the imaginary part of its
-- unit quaternion. The real part is not negative. Rounding may
-- make the sum of squares a little more than 1, for a half
-- turn. Mat.rot is for column vectors, and Vec:tr takes rows,
-- so it gets the quaternion of the opposite turn.

function compy.ldraw.rot_m(x, y, z)
  local square = math.max(0, 1 - (x * x + y * y + z * z))
  return Mat.rot(math.sqrt(square), -x, -y, -z)
end

-- Build the general reference matrix from 9 LDraw entries.

function compy.ldraw.ref_m(a, b, c, d, e, f, g, h, i)
  return Mat:new({
    Vec.d3(a, d, g),
    Vec.d3(b, e, h),
    Vec.d3(c, f, i)
  })
end

-- BFC defaults. Each callback takes W and returns the new W.
-- W is +1 (CCW), -1 (CW), or nil (no BFC). Passes that need
-- BFC support copy these entries into their callback table.

BFC_DEFAULTS = { }

function BFC_DEFAULTS.BFC_CERTIFY(W, sign)
  return sign
end

function BFC_DEFAULTS.BFC_NOCERTIFY(W)
  return nil
end

function BFC_DEFAULTS.BFC(W, sign)
  if W then
    return sign
  end
end

function BFC_DEFAULTS.BFC_INVERT(W)
  if W then
    return -W
  end
end

function BFC_DEFAULTS.BFC_CLIP(W, sign)
  return sign or W
end

function BFC_DEFAULTS.BFC_NOCLIP(W)
  return nil
end

-- Indexed placements that are shorthand for place(... i) with
-- a fixed orthogonal_base index. Same mapping as NAMED_INDEX
-- in transpiler/types.lua. Each pass installs these in its
-- own callback table; this constant only fixes the names.

INDEXED_PLACEMENTS = {
  placeS = 5,
  placeW = 17,
  placeE = 20,
  mirrorEW = 1,
  mirrorUD = 2,
  mirrorNS = 4
}

-- For each placement, the subfile's matrix from the parent's
-- M and the placement's own arguments

local TURNS = { }

function TURNS.placeN(M)
  return M
end

function TURNS.place(M, i)
  return compy.ldraw.orthogonal_m(i):mul(M)
end

function TURNS.stretch(M, ...)
  return Mat.diag(...):mul(M)
end

function TURNS.twist(M, ...)
  return compy.ldraw.twist_m(...):mul(M)
end

function TURNS.rot(M, ...)
  return compy.ldraw.rot_m(...):mul(M)
end

function TURNS.ref(M, ...)
  return compy.ldraw.ref_m(...):mul(M)
end

-- The named placements, placeS and the like, are place with a
-- fixed orthogonal base
local function indexed(i)
  return function(M)
    return TURNS.place(M, i)
  end
end

for name, i in pairs(INDEXED_PLACEMENTS) do
  TURNS[name] = indexed(i)
end

-- The placement callbacks of a pass. Each works out the
-- subfile's frame and calls enter(sub, q, M, T, W), which does
-- the pass's own work.

function compy.ldraw.placements(enter)
  local callbacks = { }
  for name, turn in pairs(TURNS) do
    callbacks[name] = function(M, T, W, sub, q, x, y, z, ...)
      local t = compy.ldraw.step_t(M, T, x, y, z)
      enter(sub, q, turn(M, ...), t, W)
    end
  end
  return callbacks
end
