# LDraw to Lua Transpiler

Converts LDraw files into Lua chunks for the Compy edgetest
runtime. Picking accelerated with per-Part bounding spheres and
optional back-face culling.

## Layout

    ldraw_transpile.lua
    orthogonal_bases.lua
    transpiler/
      util.lua
      emit.lua
      rotation.lua
      types.lua
      colors.lua
      base64.lua
      mpd.lua
      ldraw_color_id.lua
    compy/
      edgetest/
        main.lua
        linalg.lua
        ldraw.lua
        bfc.lua
        picking.lua
        ldraw_colors.lua

Generated model chunks are not tracked. Regenerate them from a
local LDraw library before running the Compy project.

## Transpiler

Run:

    lua ldraw_transpile.lua input.ldr output.lua

The transpiler handles Type 0 colour/category/keyword and BFC
metas, Type 1 matrix dispatch, Types 2-5 drawing calls,
identifier mangling, MPD `FILE`/`NOFILE` blocks, and MPD
`!DATA` base64 payloads.

Colour indices are resolved through
`transpiler/ldraw_color_id.lua`. Generated chunks use colour
symbols such as `Blue`, `MAIN_COLOR`, and `EDGE_COLOR` instead
of numeric LDraw colour codes. Unknown colour codes stop the
transpiler with an error.

`LDConfig.ldr` colour definitions are committed as
`compy/edgetest/ldraw_colors.lua`. Runtime code requires this
file before loading `ldraw.lua`.

BFC metas transpile to runtime calls. `0 BFC CERTIFY CCW`
becomes `BFC_CERTIFY(1)`; `0 BFC CW` becomes `BFC(-1)`; and so
on for `BFC_NOCERTIFY`, `BFC_CLIP`, `BFC_NOCLIP`. The
`INVERTNEXT` meta wraps the next Type 1 dispatch in
`BFC_INVERT(...)`. Both spec orderings of `CW CLIP` /
`CLIP CW` are accepted.

A Type 1 matrix that is a rotation, and none of the shorter
forms, becomes `rot(M, T, W, sub, colour, tx, ty, tz, x, y, z)`,
where x, y, z is the imaginary part of the rotation's unit
quaternion. Its real part, `sqrt(1 - x * x - y * y - z * z)`, is
worked out at run time.

The first line of an LDraw file is its description. It becomes
`descr("Brick  2 x  4")`. A file without a description has no
`descr` call.

LeoCAD's groups become calls around what is in them:
`0 !LEOCAD GROUP BEGIN Minifig #1` becomes
`GROUP_BEGIN("Minifig #1")`, and `0 !LEOCAD GROUP END` becomes
`GROUP_END()`.

A planar texture, `0 !TEXMAP START PLANAR`, becomes
`TEXMAP_PLANAR(M, T, "image.png", ...)` with its three points,
and `0 !TEXMAP END` becomes `TEXMAP_END()`. What is placed or
drawn between them has the texture. The fallback of a planar
texture is left out. Cylindrical and spherical textures stay
comments, and their fallback is used. `!TEXMAP NEXT` stays a
comment too, and what follows it has no texture.

## Runtime

`compy/edgetest/ldraw.lua` owns LDraw tree traversal. It
carries the current transformation matrix `M`, displacement
vector `T`, `MAIN_COLOR`, and `EDGE_COLOR` through sub-tree
calls. Each pass installs its own callbacks for the DSL names
plus three traversal hooks: `enter_ref(sub, q, m, t)`,
`leave_ref(saved)`, and `call(sub)`. The `call` hook decides
whether to descend into the sub-tree.

The drawing surface is controlled by a perspective projection
centered on the screen:

    local dz = D / z
    return CENTER_X + x * dz, CENTER_Y + y * dz

Only `edge` and `outline` draw in this iteration. `line`,
`tri`, `quad`, colour outlines, and remaining metas are
no-ops.

`compy/edgetest/picking.lua` casts a ray against the model and
returns the nearest Part hit. It computes a squared bounding
sphere radius for every Part chunk at load time and uses
`call(sub)` to skip a Part whose sphere does not intersect the
ray. Within a Part, BFC discards back-facing tri/quad before
the barycentric test, when the Part's BFC state is certified
and clipping is on.

`compy/edgetest/bfc.lua` holds the BFC state: per-file
`certified`, `winding`, `local_cull`; accumulated
`accum_cull`, `outer_sign`. `bfc_enter` snapshots the state
and flips `outer_sign` when the matrix has negative
determinant; `bfc_leave` restores. `BFC_INVERT(f)` flips
`outer_sign` for the duration of the wrapped call.

## Test Model

The edgetest project uses the pyramid model and its required
parts/primitives from a local LDraw library. Regenerate the
chunks under `compy/edgetest/` before copying the project to
Compy.
