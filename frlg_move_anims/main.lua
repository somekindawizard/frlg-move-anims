-- FRLG Modern Move Animations (local build)
--
-- Gives moves added after Gen 3 (via 1025Dex) their real battle animations in
-- FireRed/LeafGreen, instead of the engine's generic hit. The scripts are
-- pokeemerald-expansion's own animation scripts, converted by convert.py into
-- the same op tables the engine's ROM extractor produces, and played by the
-- engine's own animation VM. Moves whose animation needs effects the engine
-- has no Lua port for are left on the generic hit.
return function(mod)
  local V = require("src.core.GameVersion").get()
  if V ~= "firered" and V ~= "leafgreen" then return end

  local okD, data = pcall(function()
    local src = mod:read("anims.lua")
    return assert((loadstring or load)(src, "@frlg_move_anims/anims.lua"))()
  end)
  if not okD or type(data) ~= "table" then
    if mod.log then mod.log("frlg_move_anims: could not load anims.lua: " .. tostring(data)) end
    return
  end
  local extras = {}
  local okX, ext = pcall(function()
    local src = mod:read("extras.lua")
    if not src then return nil end
    return assert((loadstring or load)(src, "@frlg_move_anims/extras.lua"))()
  end)
  if okX and type(ext) == "function" then extras = ext end

  ------------------------------------------------------------ sprite templates
  -- The engine keeps per-template frame/affine data in three ported tables
  -- (one per callback family). New templates go into all three, each in that
  -- table's own command format.
  local function g14_cmds(seqs, affine)
    local out = {}
    for i, seq in ipairs(seqs or {}) do
      local cmds = {}
      for _, c in ipairs(seq) do
        local k = c[1]
        if k == "f" then cmds[#cmds + 1] = { f = c[2], d = c[3], h = c[4] == 1 or nil, v = c[5] == 1 or nil }
        elseif k == "a" then cmds[#cmds + 1] = { xs = c[2], ys = c[3], r = c[4], d = c[5] % 256 }
        elseif k == "j" then cmds[#cmds + 1] = { jump = c[2] }
        elseif k == "l" then cmds[#cmds + 1] = { loop = c[2] }
        else cmds[#cmds + 1] = { e = true } end
      end
      out[i - 1] = cmds
    end
    return out
  end
  local function g2_cmds(P, seqs)
    local out = {}
    for i, seq in ipairs(seqs or {}) do
      local cmds = {}
      for _, c in ipairs(seq) do
        local k = c[1]
        if k == "f" then cmds[#cmds + 1] = P.F(c[2], c[3], c[4] == 1, c[5] == 1)
        elseif k == "a" then cmds[#cmds + 1] = P.A(c[2], c[3], c[4], c[5])
        elseif k == "j" then cmds[#cmds + 1] = P.J(c[2])
        elseif k == "l" then cmds[#cmds + 1] = P.L(c[2])
        else cmds[#cmds + 1] = (seq.affine and P.AEND) or P.END end
      end
      out[i] = cmds
    end
    return out
  end

  local function register_templates()
    local ok1, T1 = pcall(require, "src.core.game3.battle.anim_port.g1_templates")
    local ok4, T4 = pcall(require, "src.core.game3.battle.anim_port.g4_templates")
    local ok2, P2 = pcall(require, "src.core.game3.battle.anim_port.g2_pret")
    local ok2t, T2 = pcall(require, "src.core.game3.battle.anim_port.g2_templates")
    local ok3, D3 = pcall(require, "src.core.game3.battle.anim_port.g3_data")
    local function g3_cmds(seqs)
      local out = {}
      for i, seq in ipairs(seqs or {}) do
        local cmds = {}
        for _, c in ipairs(seq) do
          local k = c[1]
          if k == "f" then cmds[#cmds + 1] = { f = c[2], d = c[3], h = c[4] == 1 and 1 or nil, v = c[5] == 1 and 1 or nil }
          elseif k == "a" then cmds[#cmds + 1] = { x = c[2], y = c[3], r = c[4], d = c[5] }
          elseif k == "j" then cmds[#cmds + 1] = { j = c[2] }
          elseif k == "l" then cmds[#cmds + 1] = { l = c[2] }
          else cmds[#cmds + 1] = { e = 1 } end
        end
        out[i] = cmds
      end
      return out
    end
    for name, t in pairs(data.templates or {}) do
      local tag, pal = t.tag, t.pal or t.tag
      if ok1 and type(T1) == "table" and T1[name] == nil then
        T1[name] = { tag = tag, pal = pal, w = t.w, h = t.h, affineMode = t.affineMode, objBlend = t.blend,
          priority = t.priority, anims = g14_cmds(t.anims), affine = g14_cmds(t.affine) }
      end
      if ok3 and type(D3) == "table" and type(D3.templates) == "table" and D3.templates[name] == nil then
        D3.templates[name] = { tag = tag, w = t.w, h = t.h, aff = t.affineMode, blend = t.blend and 1 or 0,
          anims = g3_cmds(t.anims), affine = g3_cmds(t.affine) }
      end
      if ok4 and type(T4) == "table" and T4[name] == nil then
        T4[name] = { tag = tag, w = t.w, h = t.h, affineMode = t.affineMode, anims = g14_cmds(t.anims),
          affine = g14_cmds(t.affine) }
      end
      if ok2 and type(P2) == "table" and P2.F then
        local aff = {}
        for i, seq in ipairs(t.affine or {}) do
          local cmds = {}
          for _, c in ipairs(seq) do
            if c[1] == "a" then cmds[#cmds + 1] = P2.A(c[2], c[3], c[4], c[5])
            elseif c[1] == "j" then cmds[#cmds + 1] = P2.AJ(c[2])
            elseif c[1] == "l" then cmds[#cmds + 1] = P2.AL(c[2])
            else cmds[#cmds + 1] = P2.AEND end
          end
          aff[i] = cmds
        end
        local row = { tag = tag, w = t.w, h = t.h, affineMode = t.affineMode, blend = t.blend, priority = t.priority,
          anims = g2_cmds(P2, t.anims), affine = aff, cbName = t.cb }
        if ok2t and type(T2) == "table" and T2[name] == nil then T2[name] = row end
        if type(P2.TEMPLATES) == "table" and P2.TEMPLATES[name] == nil then P2.TEMPLATES[name] = row end
      end
    end
  end
  local okT, errT = pcall(register_templates)
  if not okT and mod.log then mod.log("frlg_move_anims: templates: " .. tostring(errT)) end

  ------------------------------------------------------------ scripts
  local Anim = require("src.core.game3.battle.anim")
  local injectedInto = nil

  -- New sprite sheets (tags FireRed doesn't have), in the extractor's format.
  local tagMeta = {}
  local okM, metaOrErr = pcall(function()
    local src = mod:read("tags_meta.lua")
    return src and assert((loadstring or load)(src, "@frlg_move_anims/tags_meta.lua"))() or {}
  end)
  if okM and type(metaOrErr) == "table" then tagMeta = metaOrErr end

  local function hydrate(tag, info)
    if not (love and love.graphics and love.image and love.filesystem) then return end
    local bytes = mod:read(info.file)
    if type(bytes) ~= "string" then return end
    local okI, image = pcall(function()
      local img = love.graphics.newImage(love.image.newImageData(love.filesystem.newFileData(bytes, info.file)))
      img:setFilter("nearest", "nearest")
      return img
    end)
    if not okI or not image then return end
    info.image = image
    info.w, info.h = image:getWidth(), image:getHeight()
    local okP, AnimPal = pcall(require, "src.core.game3.battle.anim_pal")
    if okP and AnimPal.hydrateIndex then
      pcall(AnimPal.hydrateIndex, info, tag, image, function(f) return mod:read(f) end)
    end
  end

  local function inject(pack)
    if type(pack) ~= "table" or injectedInto == pack then return end
    injectedInto = pack
    pack.labels = pack.labels or {}
    for k, v in pairs(data.labels or {}) do
      if pack.labels[k] == nil then pack.labels[k] = v end
    end
    pack.tags = pack.tags or {}
    pack.tagPals = pack.tagPals or {}
    for tag, m in pairs(tagMeta) do
      if pack.tags[tag] == nil then
        local info = { file = m.file, idxFile = m.idxFile, pal = m.pal, w = m.w, h = m.h,
          frameW = m.frameW, frameH = m.frameH }
        pack.tags[tag] = info
        if pack.tagPals[tag] == nil then pack.tagPals[tag] = m.pal end
        local okH, errH = pcall(hydrate, tag, info)
        if not okH and mod.log then mod.log("frlg_move_anims: tag " .. tag .. ": " .. tostring(errH)) end
      end
    end
  end

  local Moves
  local function numOf(moveId)
    local n = tonumber(moveId)
    if n then return n end
    if not Moves then
      local ok, M = pcall(require, "src.core.game3.battle.moves")
      Moves = ok and M or false
    end
    return Moves and Moves.numForName and Moves.numForName(moveId) or nil
  end

  local scriptForMove = Anim.scriptForMove
  Anim.scriptForMove = function(moveId, ...)
    local n = numOf(moveId)
    local mine = n and n > 354 and data.moves[n]
    if mine then
      local okP, pack = pcall(Anim.preloadPack)
      if okP then inject(pack) end
      if injectedInto then return mine end
    end
    return scriptForMove(moveId, ...)
  end

  -- extra Lua ports of effects the engine lacks (filled in by extras.lua)
  if type(extras) == "function" then
    local okE, errE = pcall(extras, mod, data)
    if not okE and mod.log then mod.log("frlg_move_anims: extras: " .. tostring(errE)) end
  end

  mod.exports = mod.exports or {}
  mod.exports.moves = data.moves
end
