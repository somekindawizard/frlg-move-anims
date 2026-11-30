-- Lua ports of pokeemerald-expansion battle animation effects the engine has
-- no port for. Written against the engine's own pret-emulation layer
-- (src/core/game3/battle/anim_port/g2_pret.lua), the same one its FireRed
-- ports use. Each port cites its Expansion source.
--
-- FireRed's trainer battles are single battles, so effects that only touch a
-- battler partner are exact no-ops here (the partner does not exist).
return function(mod, data)
  local P = require("src.core.game3.battle.anim_port.g2_pret")
  local AnimTasks = require("src.core.game3.battle.anim_tasks")
  local AnimCallbacks = require("src.core.game3.battle.anim_callbacks")

  local TASKS, CB = {}, {}
  local ARG_RET_ID = 7

  local function affineCmds(list)
    local out = {}
    for i, c in ipairs(list) do
      if c == "end" then out[i] = P.AEND else out[i] = P.A(c[1], c[2], c[3], c[4]) end
    end
    return out
  end

  local function done(t) P.destroyTask(t) end
  local function affine_until_done(t)
    if not P.RunAffineAnimFromTaskData(t) then P.destroyTask(t) end
  end
  local function affineTask(which, cmds)
    return function(t)
      local m = P.monById(which)
      if not m then return P.destroyTask(t) end
      P.PrepareAffineAnimInTaskData(t, m, cmds)
      t.func = affine_until_done
    end
  end

  -- battle_anim_new.c: sSquishTargetAffineAnimCmds / sSquishTargetShortAffineAnimCmds
  TASKS.SquishTarget = affineTask(1, affineCmds({ { 0, 64, 0, 16 }, { 0, 0, 0, 64 }, { 0, -64, 0, 16 }, "end" }))
  TASKS.SquishTargetShort = affineTask(1, affineCmds({ { 0, 64, 0, 4 }, { 0, 0, 0, 16 }, { 0, -64, 0, 4 }, "end" }))
  -- battle_anim_effects_1.c: sCompressTargetHorizontallyAffineAnimCmds(+Fast)
  TASKS.CompressTargetHorizontally = affineTask(1, affineCmds({ { 64, 0, 0, 16 }, { 0, 0, 0, 64 }, { -64, 0, 0, 16 }, "end" }))
  TASKS.CompressTargetHorizontallyFast = affineTask(1, affineCmds({ { 32, 0, 0, 16 }, { 0, 0, 0, 32 }, { -32, 0, 0, 16 }, "end" }))
  -- battle_anim_effects_2.c: gShrinkAndGrowAffineAnimCmds (attacker)
  TASKS.ShrinkAndGrow = affineTask(0, affineCmds({ { 4, 5, 0, 12 }, { 0, 0, 0, 24 }, { -4, -5, 0, 6 }, "end" }))

  -- battle_anim_utility_funcs.c:1049 (never a double battle here)
  TASKS.IsDoubleBattle = function(t) P.setArg(7, 0); done(t) end
  -- battle_anim_new.c AnimTask_IsTargetPartner (no partner in singles)
  TASKS.IsTargetPartner = function(t) P.setArg(ARG_RET_ID, 0); done(t) end
  -- battle_anim_utility_funcs.c:1064 (in singles the target already is the opposite battler)
  TASKS.SetAnimTargetToAttackerOpposite = done
  -- battle_anim_new.c:8793
  TASKS.RandomBool = function(t) P.setArg(ARG_RET_ID, (P.Random() % 2 == 0) and 1 or 0); done(t) end
  -- battle_anim_utility_funcs.c:886 (FireRed has no terrain: STATUS_FIELD_TERRAIN none = 0)
  TASKS.GetFieldTerrain = function(t) P.setArg(0, 0); done(t) end
  -- battle_anim_new.c:8850 (no Commander in FireRed: ANIM_ORDER_UP_NONE = 0)
  TASKS.GetCommanderType = function(t) P.setArg(ARG_RET_ID, 0); done(t) end
  -- partner-only effects: the partner does not exist in a single battle
  TASKS.ShakeTargetPartnerBasedOnMovePowerOrDmg = done
  TASKS.AllySwitchAttacker = done
  TASKS.AllySwitchPartner = done

  -- battle_anim_new.c:7933 / 7920 / AnimTask_AllBattlersInvisible.
  -- Hides battlers other than attacker/target (none exist in singles);
  -- AllBattlersInvisible hides everyone, and AllBattlersVisible shows again
  -- whoever those hid.
  local hiddenByUs = {}
  TASKS.AllBattlersInvisibleExceptAttackerAndTarget = done
  TASKS.AllBattlersInvisible = function(t)
    for _, b in ipairs({ "player", "enemy" }) do
      local m = P.mon(b)
      if m and not m.invisible then m.invisible = true; hiddenByUs[b] = true end
    end
    done(t)
  end
  TASKS.AllBattlersVisible = function(t)
    for b in pairs(hiddenByUs) do
      local m = P.mon(b)
      if m then m.invisible = false end
      hiddenByUs[b] = nil
    end
    done(t)
  end

  ----------------------------------------------------------- sprite callbacks
  local function targetFromArg(i)
    return P.battler(P.arg(i))
  end

  -- battle_anim_fight.c:741
  local function brickBreakWallStep(s)
    local d = s.data
    if d[0] == 0 then
      d[1] = d[1] - 1
      if d[1] == 0 then
        if d[2] == 0 then P.DestroyAnimSprite(s) else d[0] = d[0] + 1 end
      end
    elseif d[0] == 1 then
      d[1] = d[1] + 1
      if d[1] > 1 then
        d[1] = 0
        d[3] = d[3] + 1
        s.x2 = (d[3] % 2 == 1) and 2 or -2
      end
      d[2] = d[2] - 1
      if d[2] == 0 then P.DestroyAnimSprite(s) end
    end
  end

  -- battle_anim_new.c:7056
  CB.SpriteCB_SpriteOnMonForDuration = function(s)
    local b = targetFromArg(0)
    if not b or not P.monVisible(b) then return P.DestroyAnimSprite(s) end
    s.x = P.coord(b, P.COORD_X) + P.arg(1)
    s.y = P.coord(b, P.COORD_Y) + P.arg(2)
    s.data[0] = 0
    s.data[1] = P.arg(3)
    s.data[2] = P.arg(4)
    s.data[3] = 0
    s.pcb = brickBreakWallStep
  end

  -- battle_anim_new.c:8407
  CB.SpriteCB_SpriteOnMonUntilAffineAnimEnds = function(s)
    local b = targetFromArg(0)
    if not b or not P.monVisible(b) then return P.DestroyAnimSprite(s) end
    s.x = P.coord(b, P.COORD_X_2)
    s.y = P.coord(b, P.COORD_Y_PIC_OFFSET)
    P.storeCallback(s, P.DestroySpriteAndMatrix)
    s.pcb = P.RunStoredCallbackWhenAffineAnimEnds
  end

  -- battle_anim_new.c:7703
  CB.SpriteCB_SurroundingRing = function(s)
    local a = P.atk()
    s.x = P.coord(a, P.COORD_X)
    s.y = P.coord(a, P.COORD_Y) + 40
    s.data[0] = 13
    s.data[2] = s.x
    s.data[4] = s.y - 72
    s.pcb = P.StartAnimLinearTranslation
    P.storeCallback(s, P.DestroyAnimSprite)
  end

  -- battle_anim_water.c:821
  local function flyUpTargetStep(s)
    if s.y2 <= s.data[0] then return P.DestroyAnimSprite(s) end
    s.y2 = s.y2 - s.data[1]
  end
  -- battle_anim_water.c:810
  CB.AnimFlyUpTarget = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    s.y2 = s.y2 + P.div(P.coordAttr(P.tgt(), P.ATTR_HEIGHT), 2)
    s.y2 = s.y2 + P.arg(1)
    s.data[0] = P.arg(2)
    s.data[1] = P.arg(3)
    s.pcb = flyUpTargetStep
    flyUpTargetStep(s)
  end

  -- battle_anim_new.c:7253
  local function fallingObjectStep(s)
    local d = s.data
    if d[0] == 0 then
      s.y2 = s.y2 + d[3]
      if s.y2 >= 0 then s.y2 = 0; d[0] = d[0] + 1 end
    elseif d[0] == 1 then
      d[1] = d[1] + 1
      if d[1] > 0 then
        d[1] = 0
        s.invisible = not s.invisible
        d[2] = d[2] + 1
        if d[2] == 10 then P.DestroySpriteAndMatrix(s) end
      end
    end
  end
  -- battle_anim_new.c:7228
  CB.SpriteCB_FallingObject = function(s)
    local b = targetFromArg(3)
    if not b or not P.monVisible(b) then return P.DestroyAnimSprite(s) end
    s.x = P.coord(b, P.COORD_X)
    s.x2 = P.arg(0)
    s.y = P.arg(1)
    s.y2 = -P.arg(1)
    if P.isPlayer(P.tgt()) then
      s.y = s.y + 45
      s.y2 = s.y2 - 45
    end
    s.data[3] = P.arg(2)
    s.pcb = fallingObjectStep
  end

  ----------------------------------------------------------- wave 2: one-move effects
  local function atkIsOpponent() return not P.isPlayer(P.atk()) end
  local function destroyWhenAffineEnds(s)
    P.storeCallback(s, P.DestroyAnimSprite)
    s.pcb = P.RunStoredCallbackWhenAffineAnimEnds
  end

  -- battle_anim_effects_1.c:2975 (HAMMER_X_OFFSET 40, HAMMER_PUNCH_WAIT_FRAMES 37)
  local function woodHammerWaitForDestruction(s)
    if s.affineAnimEnded then P.DestroySpriteAndMatrix(s) end
  end
  local function woodHammerWaitForPunch(s)
    if not s.affineAnimEnded then return end
    if s.data[6] ~= 0 then
      s.data[6] = s.data[6] - 1
      if s.data[6] % 2 == 1 then
        if P.div(s.data[6], 2) % 2 == 1 then s.x2 = s.x2 + 1 else s.x2 = s.x2 - 1 end
      end
      return
    end
    P.startAffineAnim(s, atkIsOpponent() and 3 or 2)
    s.pcb = woodHammerWaitForDestruction
  end
  CB.AnimWoodHammerHammer = function(s)
    if atkIsOpponent() then s.x = s.x + 40; P.startAffineAnim(s, 1)
    else s.x = s.x - 40; P.startAffineAnim(s, 0) end
    s.data[6] = 37
    s.pcb = woodHammerWaitForPunch
  end

  -- battle_anim_normal.c:289
  CB.AnimMovePowerSwapGuardSwap = function(s)
    P.startAnim(s, P.arg(2))
    if P.arg(3) == 0 then
      P.InitSpritePosToAnimAttacker(s, true)
      s.data[2] = P.coord(P.tgt(), P.COORD_X)
      s.data[4] = P.coord(P.tgt(), P.COORD_Y)
    else
      P.InitSpritePosToAnimTarget(s, true)
      s.data[2] = P.coord(P.atk(), P.COORD_X)
      s.data[4] = P.coord(P.atk(), P.COORD_Y)
    end
    s.data[0] = P.arg(4)
    s.data[5] = P.arg(5)
    P.InitAnimArcTranslation(s)
    s.pcb = function(sp) if P.TranslateAnimHorizontalArc(sp) then P.DestroyAnimSprite(sp) end end
  end

  -- battle_anim_fight.c:422 / battle_anim_dark.c:263 / battle_anim_water.c:571 (identical bodies)
  local function affineOnAttackerOrTarget(s)
    P.startAffineAnim(s, P.arg(3))
    if P.arg(2) == 0 then P.InitSpritePosToAnimAttacker(s, true) else P.InitSpritePosToAnimTarget(s, true) end
    destroyWhenAffineEnds(s)
  end
  CB.AnimForcePalm = affineOnAttackerOrTarget
  CB.AnimPunishment = affineOnAttackerOrTarget
  CB.AnimAquaTail = affineOnAttackerOrTarget

  -- battle_anim_new.c:8601 (Dynamax growth is never running in FireRed)
  local function maxFlutterbyStep2(s)
    s.invisible = false
    if P.TranslateAnimHorizontalArc(s) then P.DestroySpriteAndMatrix(s) end
  end
  CB.SpriteCB_MaxFlutterby = function(s)
    P.InitSpritePosToAnimAttacker(s, false)
    s.data[0] = 0x10
    s.data[2] = P.coord(P.tgt(), P.COORD_X_2)
    s.data[4] = P.coord(P.tgt(), P.COORD_Y_PIC_OFFSET)
    s.data[5] = P.arg(2)
    s.pcb = function(sp)
      P.playSE("SE_M_SAND_ATTACK")
      P.startAffineAnim(sp, 1)
      P.InitAnimArcTranslation(sp)
      sp.pcb = maxFlutterbyStep2
    end
  end

  -- battle_anim_new.c:7461
  local function lockingJawFinish(s)
    s.data[3] = s.data[3] - 1
    if s.data[3] <= s.data[6] then P.DestroySpriteAndMatrix(s) end
  end
  local function lockingJawStep(s)
    s.data[4] = P.s16(s.data[4] + s.data[0])
    s.data[5] = P.s16(s.data[5] + s.data[1])
    s.x2 = P.asr(s.data[4], 8)
    s.y2 = P.asr(s.data[5], 8)
    s.data[3] = s.data[3] + 1
    if s.data[3] == s.data[2] then s.pcb = lockingJawFinish end
  end
  CB.SpriteCB_LockingJaw = function(s)
    s.x = s.x + P.arg(0)
    s.y = s.y + P.arg(1)
    P.startAffineAnim(s, P.arg(2))
    s.data[0] = P.arg(3)
    s.data[1] = P.arg(4)
    s.data[2] = P.arg(5)
    s.data[6] = -P.arg(6)
    s.pcb = lockingJawStep
  end

  -- battle_anim_bug.c:287
  local function stringWrapStep(s)
    s.data[0] = s.data[0] + 1
    if s.data[0] == 3 then s.data[0] = 0; s.invisible = not s.invisible end
    s.data[1] = s.data[1] + 1
    if s.data[1] == 51 then P.DestroyAnimSprite(s) end
  end
  -- battle_anim_new.c:7078
  CB.SpriteCB_ToxicThreadWrap = function(s)
    if atkIsOpponent() then s.x = s.x - P.arg(0) else s.x = s.x + P.arg(0) end
    s.y = s.y + P.arg(1)
    if P.isPlayer(P.tgt()) then s.y = s.y + 8 end
    s.pcb = stringWrapStep
  end

  -- battle_anim_new.c:7683 + 6851 InitSpritePosToGivenTarget
  CB.SpriteCB_AnimSpriteOnSelectedMonPos = function(s)
    s.pcb = function(sp)
      if sp.data[0] == 0 then
        local b = targetFromArg(2)
        if not b or not P.monVisible(b) then return P.DestroyAnimSprite(sp) end
        sp.x = P.coord(b, P.COORD_X)
        sp.y = P.coord(b, P.COORD_Y)
        P.SetAnimSpriteInitialXOffset(sp, P.arg(0))
        sp.y2 = P.arg(1)
        sp.data[0] = sp.data[0] + 1
      elseif sp.animEnded or sp.affineAnimEnded then
        P.DestroySpriteAndMatrix(sp)
      end
    end
    s.pcb(s)
  end

  -- battle_anim_effects_1.c:3311 / 3284
  local function pluckParticle(s)
    if s.data[0] > 0 then
      local yv, xv = s.data[5], s.data[2]
      s.y = s.y - yv
      s.x = s.x + xv
      if s.data[0] % 7 == 0 then s.data[5] = yv - 1 end
      s.data[0] = s.data[0] - 1
    else
      s.pcb = P.DestroyAnimSprite
    end
  end
  CB.AnimPluck = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    s.data[0] = P.arg(2)
    s.data[5] = P.arg(3)
    s.data[2] = P.arg(4)
    s.x = s.x + P.arg(0)
    s.y = s.y + P.arg(1)
    s.pcb = pluckParticle
  end

  -- battle_anim_poison.c:453 / battle_anim_effects_1.c:2900 (identical; no ally targets in singles)
  local function bounceToTargetStep(s)
    if not P.AnimTranslateLinear(s) then
      s.y2 = s.y2 + P.Sin(P.asr(s.data[7], 8), s.data[5])
      s.data[7] = P.s16(s.data[7] + s.data[6])
    else
      P.DestroyAnimSprite(s)
    end
  end
  local function bounceToTarget(s)
    P.InitSpritePosToAnimTarget(s, true)
    local dx = P.arg(2)
    if atkIsOpponent() then dx = -dx end
    s.data[0] = P.arg(3)
    s.data[1] = s.x
    s.data[2] = s.x + dx
    s.data[3] = s.y
    s.data[4] = s.y
    P.InitAnimLinearTranslation(s)
    s.data[5] = P.arg(5)
    s.data[6] = P.arg(4)
    s.data[7] = 0
    s.pcb = bounceToTargetStep
  end
  CB.AnimSuckerPunch = bounceToTarget
  CB.AnimGrassKnot = bounceToTarget

  -- battle_anim_effects_1.c:7310
  CB.AnimPoisonJabProjectile = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    local tx = P.coord(P.tgt(), P.COORD_X_2)
    local ty = P.coord(P.tgt(), P.COORD_Y_PIC_OFFSET)
    local rot = P.ArcTan2Neg(tx - s.x, ty - s.y)
    P.trySetRotScale(s, false, 0x100, 0x100, rot)
    s.data[0] = P.arg(2)
    s.data[2] = tx
    s.data[4] = ty
    s.pcb = P.StartAnimLinearTranslation
    P.storeCallback(s, P.DestroyAnimSprite)
  end

  -- battle_anim_dragon.c:316 / 343
  local function dragonRushStep(s)
    s.data[1] = (s.data[1] + s.data[0]) % 256
    s.x2 = P.Cos(s.data[1], 20)
    s.y2 = P.Sin(s.data[1], 20)
    if s.animEnded then P.DestroyAnimSprite(s) end
    s.data[2] = s.data[2] + 1
  end
  CB.AnimDragonRush = function(s)
    if P.isPlayer(P.tgt()) then
      s.x = s.x - P.arg(0); s.y = s.y + P.arg(1)
      s.data[0] = -11; s.data[1] = 192
      P.startAffineAnim(s, 1)
    else
      s.data[0] = 11; s.data[1] = 192
      s.x = s.x + P.arg(0); s.y = s.y + P.arg(1)
    end
    s.pcb = dragonRushStep
  end

  -- battle_anim_psychic.c:435 (not a contest; no ally targets in singles)
  CB.AnimPsychoCut = function(s)
    local a1, a2, a3 = P.arg(1), P.arg(2), P.arg(3)
    if atkIsOpponent() then a2, a1, a3 = -a2, -a1, -a3; P.setArg(1, a1); P.setArg(2, a2); P.setArg(3, a3) end
    P.InitSpritePosToAnimAttacker(s, true)
    local lx = P.coord(P.tgt(), P.COORD_X_2) + a2
    local ly = P.coord(P.tgt(), P.COORD_Y_PIC_OFFSET) + a3
    local rot = P.u16(P.ArcTan2Neg(lx - s.x, ly - s.y) + 0xC000)
    P.trySetRotScale(s, false, 0x100, 0x100, rot)
    s.data[0] = P.arg(4)
    s.data[2] = lx
    s.data[4] = ly
    s.pcb = P.StartAnimLinearTranslation
    P.storeCallback(s, P.DestroyAnimSprite)
  end

  -- battle_anim_rock.c:332 / 351 / 362
  local function stealthRockStep2(s)
    if s.data[1] % 2 == 1 then s.invisible = not s.invisible end
    s.data[1] = s.data[1] + 1
    if s.data[1] == 16 then P.DestroyAnimSprite(s) end
  end
  local function stealthRockStep(s)
    if P.TranslateAnimHorizontalArc(s) then
      s.data[0] = 30
      s.data[1] = 0
      s.pcb = P.WaitAnimForDuration
      P.storeCallback(s, stealthRockStep2)
    end
  end
  CB.AnimStealthRock = function(s)
    P.InitSpritePosToAnimAttacker(s, true)
    local x, y = P.SetAverageBattlerPositions(P.tgt(), false)
    local dx = P.arg(2)
    if atkIsOpponent() then dx = -dx end
    s.data[0] = P.arg(4)
    s.data[2] = x + dx
    s.data[4] = y + P.arg(3)
    s.data[5] = -50
    P.InitAnimArcTranslation(s)
    s.pcb = stealthRockStep
  end

  ----------------------------------------------------------- wave 3
  local function destroyWhenArcDone(s) if P.TranslateAnimHorizontalArc(s) then P.DestroyAnimSprite(s) end end
  local function destroyMatrixWhenArcDone(s) if P.TranslateAnimHorizontalArc(s) then P.DestroySpriteAndMatrix(s) end end
  local function flipX(v) if atkIsOpponent() then return -v end return v end

  -- battle_anim_effects_1.c:3352 / 3323
  CB.AnimMoveFeintSwipe = function(s)
    P.setArg(0, flipX(P.arg(0)))
    P.InitSpritePosToAnimTarget(s, true)
    s.data[0] = P.arg(2); s.data[6] = P.arg(2)
    s.data[1] = s.x; s.data[2] = s.x + 64
    s.data[3] = s.y; s.data[4] = s.y
    s.data[5] = 0
    P.InitAnimLinearTranslation(s)
    s.pcb = function(sp)
      if sp.data[5] == 0 then
        if P.AnimTranslateLinear(sp) then
          sp.x2 = 0; sp.x = sp.x + 64
          sp.data[5] = 1
          sp.data[0] = sp.data[6]
          sp.data[1] = sp.x; sp.data[2] = sp.x - 64
          sp.data[3] = sp.y; sp.data[4] = sp.y
          P.InitAnimLinearTranslation(sp)
        end
      elseif P.AnimTranslateLinear(sp) then
        sp.pcb = P.DestroyAnimSprite
      end
    end
  end
  -- battle_anim_effects_1.c:3370
  CB.AnimMoveFeintZoom = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    P.storeCallback(s, P.DestroySpriteAndMatrix)
    s.pcb = P.RunStoredCallbackWhenAffineAnimEnds
  end

  -- battle_anim_effects_1.c:3475 / 3455
  CB.AnimMoveAccupressure = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    s.data[0] = P.arg(2)
    s.data[1] = s.x; s.data[2] = P.coord(P.tgt(), P.COORD_X)
    s.data[3] = s.y; s.data[4] = P.coord(P.tgt(), P.COORD_Y)
    s.data[5] = 0
    P.InitAnimLinearTranslation(s)
    s.pcb = function(sp)
      if sp.data[5] == 0 then
        if P.AnimTranslateLinear(sp) then P.startAffineAnim(sp, 1); sp.data[5] = 1 end
      elseif sp.affineAnimEnded then
        P.DestroyAnimSprite(sp)
      end
    end
  end

  -- battle_anim_effects_1.c:3391 / 3377
  CB.AnimMoveTrumpCard = function(s)
    P.setArg(0, flipX(P.arg(0)))
    P.InitSpritePosToAnimTarget(s, true)
    P.startAnim(s, P.arg(2))
    s.data[0] = P.arg(3)
    s.data[1] = s.x; s.data[2] = s.x - 80
    s.data[3] = s.y; s.data[4] = s.y
    s.data[5] = 128
    s.data[6] = (s.data[0] ~= 0) and P.div(128, s.data[0]) or 0
    P.InitAnimLinearTranslation(s)
    s.pcb = function(sp)
      if P.AnimTranslateLinear(sp) then P.DestroyAnimSprite(sp)
      else
        sp.y2 = P.Sin(sp.data[5] % 256, -20)
        sp.data[5] = sp.data[5] - sp.data[6]
      end
    end
  end
  -- battle_anim_effects_1.c:3440 / 3410
  CB.AnimMoveTrumpCardParticle = function(s)
    P.setArg(0, flipX(P.arg(0)))
    P.InitSpritePosToAnimTarget(s, true)
    P.startAnim(s, P.arg(2))
    P.startAffineAnim(s, P.arg(6))
    s.data[0] = P.arg(3); s.data[1] = P.arg(4); s.data[2] = P.arg(5)
    s.pcb = function(sp)
      if sp.data[0] > 0 then
        local yv, xv = sp.data[2], sp.data[1]
        sp.y = sp.y - yv
        sp.x = sp.x + xv
        if sp.data[0] % 2 == 0 then
          if xv > 0 then xv = xv - 1 elseif xv < 0 then xv = xv + 1 end
          if yv > 0 then yv = yv - 1 elseif yv < 0 then yv = yv + 1 end
          sp.data[1] = xv; sp.data[2] = yv
        end
        sp.data[0] = sp.data[0] - 1
      else
        sp.pcb = P.DestroyAnimSprite
      end
    end
  end

  -- battle_anim_effects_1.c:3516 / 3488
  CB.AnimMoveWringOut = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    if P.arg(5) == 1 then s.objBlend = true end
    s.data[0] = (P.arg(2) ~= 0) and P.div(256, P.arg(2)) or 256
    s.data[1] = P.arg(3)
    s.data[2] = P.arg(4)
    s.data[3] = 64
    s.pcb = function(sp)
      local d = sp.data
      sp.x2 = P.Cos(d[3] % 256, d[2])
      sp.y2 = P.Sin(d[3] % 256, d[2])
      if d[1] > 0 then
        if d[3] + d[0] >= 256 then d[3] = (d[0] + d[3]) % 256; d[1] = d[1] - 1
        else d[3] = d[3] + d[0] end
      elseif d[3] < 64 then
        d[3] = d[3] + d[0]
      else
        P.DestroyAnimSprite(sp)
      end
    end
  end

  -- battle_anim_effects_1.c:3275 / 3259
  CB.AnimMoveSmallCloud = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    s.data[0] = P.arg(3); s.data[1] = P.arg(4)
    s.pcb = function(sp)
      sp.x2 = sp.x2 + sp.data[0]
      sp.y2 = sp.y2 + sp.data[1]
      if sp.affineAnimEnded then P.DestroyAnimSprite(sp) end
    end
    P.startAffineAnim(s, P.arg(2) + 1)
  end
  -- battle_anim_effects_1.c:3247
  CB.AnimMoveWorrySeed = function(s)
    P.InitSpritePosToAnimAttacker(s, true)
    s.data[2] = P.coord(P.tgt(), P.COORD_X)
    s.data[4] = P.coord(P.tgt(), P.COORD_Y)
    s.data[0] = P.arg(2); s.data[5] = P.arg(3)
    P.InitAnimArcTranslation(s)
    s.pcb = destroyWhenArcDone
  end

  -- battle_anim_effects_1.c:7298 / 7286 (gRockPolishStreak_AffineAnimCmds has 10 entries)
  CB.AnimRockPolishSparkle = function(s)
    P.InitSpritePosToAnimAttacker(s, true)
    P.storeCallback(s, P.DestroySpriteAndMatrix)
    s.pcb = P.RunStoredCallbackWhenAnimEnds
  end
  CB.AnimRockPolishStreak = function(s)
    local n = P.Random() % 10
    P.InitSpritePosToAnimAttacker(s, true)
    P.startAffineAnim(s, n)
    P.storeCallback(s, P.DestroySpriteAndMatrix)
    s.pcb = P.RunStoredCallbackWhenAnimEnds
  end

  -- battle_anim_effects_1.c:7328 (tint the slash sprite red)
  TASKS.BlendNightSlash = function(t)
    P.palBlend("tag:SLASH", 6, 0x001F)
    done(t)
  end

  -- battle_anim_water.c:585 / battle_anim_effects_3.c:5540 (same step as AnimDragonRush)
  local function knockOffStep(s)
    s.data[1] = (s.data[1] + s.data[0]) % 256
    s.x2 = P.Cos(s.data[1], 20)
    s.y2 = P.Sin(s.data[1], 20)
    if s.animEnded then P.DestroyAnimSprite(s) end
    s.data[2] = s.data[2] + 1
  end
  CB.AnimKnockOffAquaTail = CB.AnimDragonRush
  -- battle_anim_new.c:8323
  CB.SpriteCB_LashOutStrike = function(s)
    local flip = P.isPlayer(P.tgt())
    if P.arg(2) ~= 0 then flip = not flip end
    s.data[0] = 11
    if flip then s.x = s.x - P.arg(0); s.data[0] = -11; P.startAffineAnim(s, 1)
    else s.x = s.x + P.arg(0) end
    s.y = s.y + P.arg(1)
    s.data[1] = 192
    s.pcb = knockOffStep
  end

  -- battle_anim_ice.c:548 / 571
  local function avalancheStep2(s)
    s.x = s.x + s.data[5]
    s.data[0] = 192; s.data[1] = s.data[5]; s.data[2] = 4; s.data[3] = 32; s.data[4] = -24
    P.storeCallback(s, P.DestroySpriteAndMatrix)
    s.pcb = P.TranslateSpriteInEllipse
    s.pcb(s)
  end
  CB.AvalancheAnim_Step = function(s)
    if P.arg(3) ~= 0 then s.x, s.y = P.SetAverageBattlerPositions(P.tgt(), false) end
    s.x = s.x + P.arg(0)
    s.y = s.y + 14
    P.startAnim(s, P.arg(1))
    P.animateSprite(s)
    s.data[0] = 0; s.data[1] = 0; s.data[2] = 4; s.data[3] = 16; s.data[4] = -70; s.data[5] = P.arg(2)
    P.storeCallback(s, avalancheStep2)
    s.pcb = P.TranslateSpriteInEllipse
    s.pcb(s)
  end

  -- battle_anim_psychic.c:485
  CB.AnimateZenHeadbutt = function(s)
    local b = (P.arg(0) == 0) and P.atk() or P.tgt()
    s.x = P.coord(b, P.COORD_X_2)
    s.y = P.coord(b, P.COORD_Y_PIC_OFFSET) + 18
    P.storeCallback(s, P.DestroySpriteAndMatrix)
    s.pcb = P.RunStoredCallbackWhenAffineAnimEnds
  end

  -- battle_anim_fire.c:493 / 502
  CB.AnimLavaPlumeOrbitScatter = function(s)
    s.x = P.coord(P.atk(), P.COORD_X_2)
    s.y = P.coord(P.atk(), P.COORD_Y_PIC_OFFSET)
    s.data[0] = P.Sin(P.arg(0) % 256, 10)
    s.data[1] = P.Cos(P.arg(0) % 256, 7)
    s.pcb = function(sp)
      sp.x2 = sp.x2 + sp.data[0]
      sp.y2 = sp.y2 + sp.data[1]
      local x = sp.x + sp.x2 + 16
      if x < 0 or x > 272 or sp.y + sp.y2 > 160 or sp.y + sp.y2 < -16 then P.DestroyAnimSprite(sp) end
    end
  end

  -- battle_anim_new.c:7767 + battle_anim_flying.c:457
  CB.AnimSkyDropBallUp = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    s.data[0] = P.arg(2); s.data[1] = P.arg(3)
    s.pcb = function(sp)
      if sp.data[0] > 0 then sp.data[0] = sp.data[0] - 1
      else
        sp.data[2] = P.s16(sp.data[2] + sp.data[1])
        sp.y2 = sp.y2 - P.asr(sp.data[2], 8)
      end
      if sp.y + sp.y2 < -32 then P.DestroyAnimSprite(sp) end
    end
    local m = P.mon(P.atk())
    if m then m.invisible = true end
  end

  -- battle_anim_fight.c:650
  local function spinningKickOrPunchFinish(s)
    P.startAffineAnim(s, 0)
    s.affineAnimPaused = true
    s.data[0] = 20
    s.pcb = P.WaitAnimForDuration
    P.storeCallback(s, P.DestroyAnimSprite)
  end
  local function placeOnGivenTarget(s, b)
    s.x = P.coord(b, P.COORD_X)
    s.y = P.coord(b, P.COORD_Y)
    P.SetAnimSpriteInitialXOffset(s, P.arg(0))
    s.y2 = P.arg(1)
  end
  -- battle_anim_new.c:7776
  CB.SpriteCB_SearingShotRock = function(s)
    local b = targetFromArg(4)
    if not b or not P.monVisible(b) then return P.DestroyAnimSprite(s) end
    placeOnGivenTarget(s, b)
    P.startAnim(s, P.arg(2))
    s.data[0] = P.arg(3)
    s.pcb = P.WaitAnimForDuration
    P.storeCallback(s, spinningKickOrPunchFinish)
  end

  -- battle_anim_new.c:7490 / 7503 / 7497
  CB.SpriteCB_LeftRightSlice = function(s)
    s.x2 = P.arg(0)
    s.data[0] = -P.arg(0)
    s.data[1] = P.arg(1)
    s.pcb = function(sp)
      sp.x2 = sp.x2 - sp.data[1]
      if sp.x2 <= sp.data[0] then
        sp.data[0] = -sp.data[0]
        sp.pcb = function(sq)
          sq.x2 = sq.x2 + sq.data[1]
          if sq.x2 >= sq.data[0] then P.DestroyAnimSprite(sq) end
        end
      end
    end
  end

  -- battle_anim_new.c:7644 / 7664 / 7671
  local function waterDropletDrop(s)
    s.y2 = s.y2 + 4
    if s.y2 >= s.data[1] then
      s.data[0] = 19
      P.startAnim(s, 1)
      s.pcb = P.WaitAnimForDuration
      P.storeCallback(s, P.DestroyAnimSprite)
    end
  end
  CB.SpriteCB_WaterDroplet = function(s)
    local b = targetFromArg(2)
    if not b or not P.monVisible(b) then return P.DestroyAnimSprite(s) end
    placeOnGivenTarget(s, b)
    s.data[1] = s.y
    s.x2 = P.arg(0)
    s.y2 = 0
    s.y = 15
    s.pcb = function(sp)
      sp.data[0] = 12
      P.startAnim(sp, 0)
      sp.pcb = P.WaitAnimForDuration
      P.storeCallback(sp, waterDropletDrop)
    end
  end

  -- battle_anim_bug.c:417
  local function missileArcStep(s)
    s.invisible = false
    if P.TranslateAnimHorizontalArc(s) then return P.DestroyAnimSprite(s) end
    local temp = {}
    for i = 0, 7 do temp[i] = s.data[i] end
    local x2, y2 = s.x + s.x2, s.y + s.y2
    if not P.TranslateAnimHorizontalArc(s) then
      local rot = P.u16(P.ArcTan2Neg(s.x + s.x2 - x2, s.y + s.y2 - y2) - 0x4000)
      P.trySetRotScale(s, false, 0x100, 0x100, rot)
      for i = 0, 7 do s.data[i] = temp[i] end
    end
  end
  -- battle_anim_new.c:8482
  CB.SpriteCB_SurgingStrikes = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    s.data[0] = P.arg(4)
    s.data[2] = P.coord(P.tgt(), P.COORD_X_2) + P.arg(2)
    s.data[4] = P.coord(P.tgt(), P.COORD_Y_PIC_OFFSET) + P.arg(3)
    s.data[5] = P.arg(5)
    P.InitAnimArcTranslation(s)
    s.pcb = missileArcStep
  end

  -- battle_anim_new.c:8265 / 8281
  CB.SpriteCB_PowerShiftBall = function(s)
    P.InitSpritePosToAnimAttacker(s, true)
    local dx = flipX(P.arg(2)); P.setArg(2, dx)
    s.data[0] = P.arg(4)
    s.data[2] = P.coord(P.atk(), P.COORD_X_2) + dx
    s.data[4] = P.coord(P.atk(), P.COORD_Y_PIC_OFFSET) + P.arg(3)
    s.data[5] = P.arg(5)
    P.InitAnimArcTranslation(s)
    s.pcb = destroyMatrixWhenArcDone
  end
  -- battle_anim_new.c:8722
  CB.SpriteCB_TripleArrowKick = function(s)
    P.InitSpritePosToAnimTarget(s, true)
    P.startAnim(s, 1)
    s.data[0] = P.arg(2)
    s.data[2] = P.coord(P.tgt(), P.COORD_X_2)
    s.data[4] = P.coord(P.tgt(), P.COORD_Y_PIC_OFFSET)
    s.data[5] = P.arg(3)
    P.InitAnimArcTranslation(s)
    s.pcb = destroyMatrixWhenArcDone
  end
  -- battle_anim_new.c:7841
  TASKS.IsAttackerPlayerSide = function(t) P.setArg(7, P.isPlayer(P.atk()) and 1 or 0); done(t) end

  -- battle_anim_new.c:7624 / 7602 (+ battle_anim_poison.c:571)
  CB.SpriteCB_AcidDripSingleTarget = function(s)
    local dx = flipX(P.arg(0)); P.setArg(0, dx)
    s.x = s.x + dx
    s.y = s.y + P.arg(1)
    s.data[0] = P.arg(4)
    s.data[2] = s.x + P.arg(2)
    s.data[4] = s.y + s.data[0]
    s.pcb = P.StartAnimLinearTranslation
    P.storeCallback(s, P.DestroyAnimSprite)
  end
  CB.SpriteCB_AcidLaunchSingleTarget = function(s)
    if P.arg(3) == 0 then P.startAnim(s, 2) end
    P.InitSpritePosToAnimTarget(s, true)
    local l1, l2 = s.x, s.y
    P.InitSpritePosToAnimAttacker(s, true)
    local a4 = flipX(P.arg(4)); P.setArg(4, a4)
    s.data[0] = P.arg(2)
    s.data[2] = l1 + a4
    s.data[4] = l2 + P.arg(5)
    s.data[5] = -30
    P.InitAnimArcTranslation(s)
    s.pcb = destroyWhenArcDone
  end

  -- battle_anim_mon_movement.c:783 / 802 / 815
  TASKS.DuckDownHop = function(t)
    local a3 = P.arg(3); if a3 == 0 then return done(t) end
    local a1 = P.arg(1); if atkIsOpponent() then a1 = -a1; P.setArg(1, a1) end
    local m = P.monById(P.arg(0))
    if not m then return done(t) end
    local d = t.data
    t.g2.mon = m
    d[1] = P.s16(P.div(a1 * 256, a3))
    d[2] = P.arg(2); d[3] = a3; d[4] = P.arg(4)
    d[5] = (P.arg(6) ~= 0) and P.s16(P.div(P.arg(5) * 256, P.arg(6))) or 0
    d[6] = P.arg(6)
    d[7] = P.s16(P.div(0x8000, a3))
    d[10], d[11], d[12] = 0, 0, 0
    local step2 = function(tt)
      local dd = tt.data
      if dd[4] > 0 then dd[4] = dd[4] - 1; return end
      dd[11] = P.s16(dd[11] + dd[1])
      tt.g2.mon.x2 = P.asr(dd[11], 8)
      tt.g2.mon.y2 = P.Sin(P.u8(P.asr(dd[10], 8)), dd[2]) + P.asr(dd[12], 8)
      dd[10] = P.s16(dd[10] + dd[7])
      dd[3] = dd[3] - 1
      if dd[3] == 0 then P.destroyTask(tt) end
    end
    t.func = function(tt)
      local dd = tt.data
      dd[12] = P.s16(dd[12] + dd[5])
      tt.g2.mon.y2 = P.asr(dd[12], 8)
      dd[6] = dd[6] - 1
      if dd[6] <= 0 then tt.func = step2 end
    end
  end

  -- battle_anim_sound_tasks.c:445 (the engine has no SE volume ramp: play the sound once)
  TASKS.PlaySeChangingVolume = function(t)
    P.playSE(P.u16(P.arg(0)), P.arg(1))
    done(t)
  end

  ----------------------------------------------------------- register
  for name, fn in pairs(TASKS) do
    local wrapped = P.task(fn)
    for _, key in ipairs({ name, "AnimTask_" .. name }) do
      if AnimTasks.REGISTRY[key] == nil then AnimTasks.REGISTRY[key] = wrapped end
    end
  end
  for name, fn in pairs(CB) do
    if AnimCallbacks[name] == nil then
      P.CB[name] = fn
      AnimCallbacks[name] = P.cb(fn)
    end
  end
  return { tasks = TASKS, callbacks = CB }
end
