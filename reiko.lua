local reiko = {}


local blockutils = require("blocks.blockutils")
local npcutils = require("npcs.npcutils")

-- Basegame character
---@type CharacterType
reiko.character = CHARACTER_LUIGI

-- Identification for the character data and path of the assets
---@type string
reiko.id = "reiko"

local afterimages

local muteSpinJump = false

local easing = require("ext.easing")

pcall(function ()
	afterimages = require("afterimages")
end)

local npcmanager = require("npcmanager")

function reiko.onInitAPI()
    registerEvent(reiko,"onStart")

    registerEvent(reiko,"onTick")
    registerEvent(reiko,"onTickEnd")
    registerEvent(reiko,"onDraw")

    registerEvent(reiko,"onPostNPCKill")
end

--Loads an img from the reiko.id directory. Will also attempt to load from a regular place if it can't find it in the directory
---@param str string
---@return LuaImageResource?
local function loadimg(str)
    if not str then return end
    str = tostring(str)
    local trylist = {reiko.id.."/"..str..".png",reiko.id.."/"..str,str..".png",str}
    for _,t in ipairs(trylist) do
        local try = Misc.resolveGraphicsFile(t)
        if try then
            return Graphics.loadImage(try)
        end
    end
    return
end

local function openPossibleSound(thing)
    if not thing then return end
	thing = tostring(thing)
	local trylist = {reiko.id.."/"..thing,"sfx/"..thing,"resources/"..thing,thing}
    for _,t in ipairs(trylist) do
        local try = Misc.resolveSoundFile(t)
        if try then
            return SFX.open(try)
        end
    end
end

reiko.chargeTime = 50

-- Charge time required for maximum speed
---@type integer
reiko.chargeMax = 100

-- SFX that plays when you start charging
---@type string|integer|Mix_Chunk?
reiko.chargeStartSFX = openPossibleSound("charge1")

-- SFX that plays when you charge enough to throw
---@type string|integer|Mix_Chunk?
reiko.chargedSFX = openPossibleSound("charge2")

-- SFX that plays when you're at maximum charge
---@type string|integer|Mix_Chunk?
reiko.chargeMaxSFX = openPossibleSound("charge3")

-- SFX that plays when you yeet the sword
---@type string|integer|Mix_Chunk?
reiko.throwSFX = 25

-- SFX that plays when you slice
---@type string|integer|Mix_Chunk?
reiko.slashSFX = 77

-- NPC ID of the sword
---@type integer
reiko.swordID = 171

-- The sword's speed when it's first charged
---@type number
reiko.swordSpeed = 3

-- The sword's speed when it's charged at its maximum
---@type number
reiko.swordSpeedMax = 6

-- GFX of the thrown sword
---@type LuaImageResource?
reiko.swordGFX = loadimg("sword")

-- Framespeed of the thrown sword
---@type integer
reiko.swordFramespeed = 4

-- Franes of the thrown sword
---@type integer
reiko.swordFrames = 4

-- Framestyle of the thrown sword
---@type integer
reiko.swordFramestyle = 1

-- Priority of the thrown sword
---@type number
reiko.swordPriority = -35

-- The thrown sword hitbox width
---@type number
reiko.swordWidth = 28

-- The throwing sword hitbox height
---@type number
reiko.swordHeight = 32

-- If reiko is allowed to move while charging her sword
---@type boolean
reiko.moveWhileCharging = true

-- If reiko is allowed to move while slashing her sword
---@type boolean
reiko.moveWhileSlashing = true

-- The sword's inherited speedX multiplier
---@type number
reiko.swordSpeedXMultiplier = 0.75

-- The sword's inherited speedY multiplier
---@type number
reiko.swordSpeedYMultiplier = 0.3

-- Volume of the charging sounds
---@type number
reiko.chargeSoundVolume = 0.5

-- How many times should the charging sounds loop (0 means looping forever)
---@type integer
reiko.chargeSoundLoops = 0

-- Initializes reiko's data
---@param p Player
local function initialize(p)
    if type(p.data.rinka) ~= "table" then
        p.data.rinka = {}
    end
    local data = p.data.rinka
    -- If the character data has been initialized
    ---@type boolean
    data.initialized = true

    -- The character ID
    ---@type string
    data.character = reiko.id

    -- The thing that governs the sword swing charge
    ---@type SoundEffect?
    data.chargeSound = nil

    -- How much charge is in the sword
    ---@type integer
    data.charge = 0

    -- the charge phase
    ---@type integer
    data.chargePhase = -1

    -- If you have your sword
    ---@type boolean
    data.hasSword = true

    -- Slash timer for slashing
    ---@type integer
    data.slashTimer = 0

    -- Storage for the charge phase
    ---@type integer
    data.storeChargePhase = -1

    -- If you're charging your sword
    ---@type boolean
    data.keepMeCoach = false

    -- The current combo from a slash
    ---@type number
    data.combo = 0

    -- The table to store what enemies have been slashed by the sword
    ---@type table
    data.harmTable = {}

    -- Direction of the slash VERTICALLY
    ---@type DirectionType
    data.slashDirection = 0
end

local function playTheSFX(thing)
    if thing then
        return SFX.play(thing)
    end
end

function reiko.onStart()
    npcmanager.registerEvent(reiko.swordID,reiko,"onTickNPC","onTickSword")
    npcmanager.registerEvent(reiko.swordID,reiko,"onTickEndNPC","onTickEndSword")
    npcmanager.registerEvent(reiko.swordID,reiko,"onDrawNPC","onDrawSword")
end

-- How long it takes a rinka sword to return to its owner
---@type integer
reiko.swordReturnTime = 32

-- Sword gravity
---@type number
reiko.swordGrav = 0.2

-- If the sword can smash blocks
---@type boolean
reiko.swordSmash = true

-- If the sword can hit blocks
---@type boolean
reiko.swordHit = true

-- If the sword can smash blocks even when returning back to its player
---@type boolean
reiko.swordSmashThrough = false

-- If the sword can hit blocks even when returning back to its player
---@type boolean
reiko.swordHitThrough = false

-- If the sword can harm NPCs, can be the harm type
---@type boolean|integer
reiko.swordHarm = HARM_TYPE_SWORD

-- If the sword can hit NPCs even when returning back to its player
---@type boolean
reiko.swordHarmThrough = true

-- If the sword can grab and collect things
---@type boolean
reiko.swordGrab = true

-- If the sword can grab and collect coins
---@type boolean
reiko.swordCoins = true

-- If the sword on returning should collect anything it can if `swordGrab` or `swordCoins` are enabled
---@type boolean
reiko.swordReturnCollect = false

-- How much time it takes for the sword to slash
---@type integer
reiko.slashTime = 20

-- How much time after a slash can it hurt
---@type integer
reiko.slashHarmTime = 8

-- Offset of the slash relative to the center of the player
reiko.slashOffset = vector(23,0)

-- width of the slash
---@type number
reiko.slashWidth = 32

-- height of the slash
---@type number
reiko.slashHeight = 48

-- If you can slash vertically
---@type boolean
reiko.verticalSlash = true

-- Slashes sword!!@!!!!!@
---@param p Player
local function slash(p)
    playTheSFX(reiko.slashSFX)
    local data = p.data.rinka
    data.slashTimer = reiko.slashTime
    data.charge = 0
    data.slashDirection = 0

    if reiko.verticalSlash then
        if p.keys.up then
            data.slashDirection = -1
        elseif p.keys.down and not p:isOnGround() then
            data.slashDirection = 1
        end
    end
end

-- A function that runs for every player that has the reiko character
---@param p Player
function reiko.onTickPlayer(p)
    -- Initialize data if we need to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= reiko.id then
        initialize(p)
    end
    local data = p.data.rinka

    data.keepMeCoach = false

    local chargeSFX = {
        reiko.chargeStartSFX,
        reiko.chargedSFX,
        reiko.chargeMaxSFX,
    }
    
    p.isSpinJumping = false

    if p.forcedState == FORCEDSTATE_NONE and not p:isDead() then
        -- NO SPINJUMPING ON MY WATCH!
        if p.character ~= CHARACTER_PEACH and p.character ~= CHARACTER_LINK and p.mount == 0 and p.keys.altJump == KEYS_PRESSED and p:isOnGround() and not (p:isUnderwater() or p:isClimbing()) then
            Audio.sounds[33].muted = true
            muteSpinJump = true
            SFX.play(1)
            p:mem(0x11C, FIELD_WORD, defines.jumpheight)
        end
        -- Swinging a sword
        if data.hasSword and p.mount == 0 then
            if data.slashTimer <= 0 then
                -- Charging your phone (your 450 C knife)
                if p.keys.altRun then
                    data.charge = data.charge + 1
                    if p.keys.right then
                        p.direction = 1
                    elseif p.keys.left then
                        p.direction = -1
                    end
                    if not reiko.moveWhileCharging then
                        p.keys.right = false
                        p.keys.left = false
                    end
                    if data.charge >= reiko.chargeMax then
                        data.chargePhase = 2
                    elseif data.charge >= reiko.chargeTime then
                        data.chargePhase = 1
                    else
                        data.chargePhase = 0
                    end
                    data.keepMeCoach = true
                    if data.chargePhase ~= data.storeChargePhase or not (data.chargeSound and data.chargeSound.isValid) then
                        if (data.chargeSound and data.chargeSound.isValid) then
                            data.chargeSound:stop()
                        end
                        data.chargeSound = SFX.play(chargeSFX[data.chargePhase+1],reiko.chargeSoundVolume,reiko.chargeSoundLoops)
                    end
                elseif data.charge >= reiko.chargeTime then
                    playTheSFX(reiko.throwSFX)
                    -- Max difference from min
                    local mxdf = reiko.chargeMax-reiko.chargeTime
                    local gradient = (data.charge-reiko.chargeTime)/mxdf
                    local sword = NPC.spawn(reiko.swordID,p.centerX,p.y,p.section,false,true)
                    sword.direction = p.direction
                    local speed = math.lerp(reiko.swordSpeed,reiko.swordSpeedMax,math.clamp(gradient))
                    sword.speedX = speed*p.direction
                    sword.speedY = -speed

                    if p.keys.up then
                        sword.speedX = sword.speedX/2
                        sword.speedY = sword.speedY*1.5
                    elseif p.keys.down then
                        sword.speedY = sword.speedY/2
                        sword.speedX = sword.speedX*1.5
                    end

                    sword.speedX = sword.speedX+p.speedX*reiko.swordSpeedXMultiplier
                    sword.speedY = sword.speedY+p.speedY*reiko.swordSpeedYMultiplier

                    data.hasSword = false
                    sword.data.player = p
                    sword.data.rinkaSword = true
                    --sword.data.returnTime = reiko.swordReturnTime*(1+gradient)
                    data.storeChargePhase = 69420

                    sword.x = sword.x+sword.width/2
                    sword.y = sword.y+sword.height/2

                    sword.width = reiko.swordWidth
                    sword.height = reiko.swordHeight

                    sword.spawnWidth = sword.width
                    sword.spawnHeight = sword.height

                    sword.x = sword.x-sword.width/2
                    sword.y = sword.y-sword.height/2
                elseif (p.keys.run == KEYS_PRESSED and not p.keys.altRun) or (data.charge > 0 and data.charge < reiko.chargeTime) then
                    slash(p)
                end
            else
                -- Sliced, maybe even diced
                if data.slashTimer > reiko.slashTime-reiko.slashHarmTime then
                    if not reiko.moveWhileSlashing then
                        p.keys.right = false
                        p.keys.left = false
                    end
                    local swordX = p.centerX+reiko.slashOffset.x*p.direction
                    local swordY = p.centerY+reiko.slashOffset.y
                    -- Gotta harm the baddies!
                    local width = reiko.slashWidth
                    local height = reiko.slashHeight
                    if data.slashDirection ~= 0 then
                        local wow = width
                        width = height
                        height = wow

                        swordX = p.centerX+reiko.slashOffset.y
                        swordY = p.centerY+reiko.slashOffset.x*data.slashDirection
                    end
                    if reiko.swordHarm then
                        for _,n in NPC.iterateIntersecting(swordX-width/2,swordY-height/2,swordX+width/2,swordY+height/2) do
                            if n.isValid and not (n.friendly or n.isGenerator or n.isHidden) then
                                if NPC.config[n.id].isinteractable then
                                    n:collect(p)
                                elseif reiko.swordHarm and not data.harmTable[n.idx] then
                                    data.harmTable[n.idx] = true
                                    local ht = HARM_TYPE_SWORD
                                    if type(reiko.swordHarm) == "number" then
                    ---@diagnostic disable-next-line: cast-local-type
                                        ht = reiko.swordHarm
                                    end
                                    data.combo = n:harm(ht,nil,data.combo)
                                end
                            end
                        end
                    end

                    if reiko.swordHit or reiko.swordSmash then
                        for _,b in Block.iterateIntersecting(swordX-width/2,swordY-height/2,swordX+width/2,swordY+height/2) do
                            if b.isValid and blockutils.hiddenFilter(b) then
                                local bonfig = Block.config[b.id]
                                if (reiko.swordSmash and (reiko.swordSmashThrough or not data.returning)) and (bonfig.smashable == 3 or bonfig.smashable == 2) and b.contentID == 0 then
                                    b:remove(true)
                                elseif (reiko.swordHit and (reiko.swordHitThrough or not data.returning)) then
                                    b:hit(false,p)
                                end
                            end
                        end
                    end
                end
            end
        end
    else
        if data.chargeSound and data.chargeSound.isValid then
            data.chargeSound:stop()
        end
        data.chargeSound = nil
    end

    if data.slashTimer <= 0 then
        data.combo = 0
        data.harmTable = {}
    end

    data.slashTimer = math.max(data.slashTimer-1,0)
    data.charge = math.clamp(data.charge,0,reiko.chargeMax)

    if data.keepMeCoach then
        data.storeChargePhase = data.chargePhase
    else
        if data.chargeSound and data.chargeSound.isValid then
            data.chargeSound:stop()
        end
        data.chargeSound = nil
        data.charge = 0
        data.chargePhase = -1
    end

    if p.character == CHARACTER_PEACH then
        -- disabling the basegame hover because that's not what we're here to do
        p:mem(0x1A,FIELD_BOOL,false)
        p:mem(0x1C,FIELD_WORD,0)
    end
end

-- Runs for le sword NPC on every tick
---@param v NPC
function reiko.onTickSword(v)
    if not v.data.rinkaSword then return end

    local data = v.data
    local config = NPC.config[v.id]
    
    if data.player then
        v.despawnTimer = math.max(v.despawnTimer)
    end

    -- Forget everything, you're not what you think you are
    v.noblockcollision = true
    v.friendly = true

    if not data.initialized then
        data.initialized = true
        data.returning = false
        data.returnTimer = 0
        data.combo = 0
        data.harmTable = {}
        data.returnTime = data.returnTime or reiko.swordReturnTime
        data.diamonds = {}
        data.frame = 0
        data.frametimer = 0
    end

    if Defines.levelFreeze then return end

    if (reiko.swordHit or reiko.swordSmash) and (reiko.swordHitThrough or reiko.swordSmashThrough or not data.returning) then
        local swordHit = reiko.swordHit or reiko.swordHitThrough
        for _,b in Block.iterateIntersecting(v.x,v.y,v.right,v.bottom) do
            if b.isValid and blockutils.hiddenFilter(b) then
                local bonfig = Block.config[b.id]
                if (reiko.swordSmash and (reiko.swordSmashThrough or not data.returning)) and (bonfig.smashable == 3 or bonfig.smashable == 2) and b.contentID == 0 then
                    b:remove(true)
                elseif (reiko.swordHit and (reiko.swordHitThrough or not data.returning)) then
                    b:hit(false,data.player)
                elseif not data.returning then
                    --SFX.play(3)
                end
                if ((v.speedY > 0 and v.centerY < b.y) or not (bonfig.semisolid or bonfig.sizable)) and not bonfig.passthrough then
                    data.returning = true
                    break
                end
            end
        end
    end

    if reiko.swordHarm and (reiko.swordHarmThrough or not data.returning) then
        for _,n in NPC.iterateIntersecting(v.x,v.y,v.right,v.bottom) do
            if n ~= v and n.isValid and not (n.friendly or n.isGenerator or n.isHidden) then
                local coined = false
                if n.data.rinkaYoink then
                    coined = true
                elseif n.id ~= 465 and NPC.config[n.id].isinteractable and (reiko.swordReturnCollect or not data.returning) and not NPC.config[n.id].iscollectablegoal then
                    if (reiko.swordGrab or reiko.swordCoins) then
                        data.diamonds[#data.diamonds+1] = n
                        if NPC.config[n.id].iscoin and reiko.swordCoins then
                            coined = true
                        end
                        n.data.rinkaYoink = v
                        SFX.play(73)
                    end
                elseif reiko.swordHarm and not data.harmTable[n.idx] then
                    data.harmTable[n.idx] = true
                    local ht = HARM_TYPE_SWORD
                    if type(reiko.swordHarm) == "number" then
    ---@diagnostic disable-next-line: cast-local-type
                        ht = reiko.swordHarm
                    end
                    data.combo = n:harm(ht,nil,data.combo)
                elseif not data.returning then
                    --SFX.play(2)
                end
                if not coined then
                    data.returning = true
                    break
                end
            end
        end
    end
    
    -- GET BACK IN THE BOUNDS!!!!
    if v.y >= v.sectionObj.boundary.bottom then
        data.returning = true
    end

    if data.returning then
        v.speedX = 0
        v.speedY = 0
        data.returnTimer = data.returnTimer + 1
        if data.player and data.player.isValid and not data.player:isDead() then
            if not data.startPos then
                data.startPos = vector(v.x,v.y)
            end
            local stopPos = vector(data.player.centerX-v.width/2,data.player.centerY-v.height/2)

            local graduation = easing.inOutQuad(data.returnTimer,0,1,data.returnTime)

            local midPos = math.lerp(data.startPos,stopPos,graduation)

            v.x = midPos.x
            v.y = midPos.y

            -- Give back le sword
            if data.returnTimer >= data.returnTime or Colliders.collide(v,data.player) then
                SFX.play(73)
                v:kill(HARM_TYPE_VANISH)
            end
        else
            v:kill(HARM_TYPE_NPC)
        end
    else
        v.speedY = v.speedY+reiko.swordGrav
    end



    -- Screw gravity!
    if not config.nogravity then
        v.speedY = v.speedY-defines.npc_grav
    end
end

-- Executes when the NPC `v` gets killed by `r` reason without being cancelled.
---@param v NPC
---@param r number
function reiko.onPostNPCKill(v,r)
    if not (v.id == reiko.swordID and v.data.rinkaSword) then return end
    local data = v.data
    if data.player then
        for _,d in ipairs(data.diamonds) do
            if d.isValid then
                d:collect(data.player)
            end
        end
        data.player.data.rinka.hasSword = true
    else
        for _,d in ipairs(data.diamonds) do
            if d.isValid then
                d.data.rinkaYoink = nil
            end
        end
    end
end

function reiko.onTick()
    if muteSpinJump then
        Audio.sounds[33].muted = false
    end
    for _,p in ipairs(Player.get()) do
        if p.isValid then
            if p.character == reiko.character then
                reiko.onTickPlayer(p)
            elseif type(p.data.rinka) == "table" then
                local data = p.data.rinka
                if data.chargeSound and data.chargeSound.isValid then
                    data.chargeSound:stop()
                end
                data.chargeSound = nil
            end
        end
    end

    for _,v in NPC.iterate() do
        if v.isValid and v.data.rinkaYoink and v.data.rinkaYoink.isValid then
            v.x = v.data.rinkaYoink.centerX-v.width/2
            v.y = v.data.rinkaYoink.centerY-v.height/2

            v.despawnTimer = math.max(v.despawnTimer,v.data.rinkaYoink.despawnTimer)
        end
    end
end

-- A function that runs for every player that has the reiko character
---@param p Player
function reiko.onTickEndPlayer(p)
    -- Initialize data if we have to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= reiko.id then
        initialize(p)
    end
    local data = p.data.rinka
end

---@param v NPC
function reiko.onTickEndSword(v)
    if not (v.data.rinkaSword and v.data.initialized) then return end

    local data = v.data
    local config = NPC.config[v.id]

    data.frametimer = data.frametimer + 1
    if data.frametimer >= reiko.swordFramespeed then
        data.frame = data.frame + 1
        data.frametimer = data.frametimer - reiko.swordFramespeed
    end

    if data.frame >= reiko.swordFrames then
        data.frame = data.frame-reiko.swordFrames
    end
end

function reiko.onTickEnd()
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == reiko.character then
            reiko.onTickEndPlayer(p)
        end
    end
end

reiko.swordDots = 40

reiko.swordDotFreq = 4

reiko.swordDotRadius = 4

-- A function that runs for every player that has the reiko character
---@param p Player
function reiko.onDrawPlayer(p)
    if p:isDead() then return end

    -- Initialize data if we want to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= reiko.id then
        initialize(p)
    end
    local data = p.data.rinka

    --Text.print(data.charge,100,100)

    if Misc.isPaused() then
        if data.chargeSound and data.chargeSound.isValid then
            data.chargeSound:stop()
        end
        data.chargeSound = nil
    end

    -- Drawing daht sword :D
    if data.slashTimer > 0 then
        Text.print("Insert slash",p.x-camera.x,p.y-(camera.y+40))
        Text.print("sprites here",p.x-camera.x,p.y-(camera.y+20))
        local swordX = p.centerX+reiko.slashOffset.x*p.direction
        local swordY = p.centerY+reiko.slashOffset.y

        
        local width = reiko.slashWidth
        local height = reiko.slashHeight

        if data.slashDirection ~= 0 then
            local wow = width
            width = height
            height = wow

            swordX = p.centerX+reiko.slashOffset.y
            swordY = p.centerY+reiko.slashOffset.x*data.slashDirection
        end

        Graphics.drawBox{
            priority = reiko.swordPriority,
            x = swordX,
            y = swordY,
            width = width,
            height = height,
            color = Color(1,0,0,0.4),
            centered = true,
            sceneCoords = true,
        }

        local sprite = reiko.swordGFX

        if sprite then
            local frame = 0

            if reiko.swordFramestyle ~= 0 and p.direction > 0 then
                frame = frame + reiko.swordFrames
            end

            local frames = reiko.swordFrames*2^reiko.swordFramestyle

            width = sprite.width
            height = sprite.height/frames

            Graphics.drawBox{
                texture = sprite,
                priority = reiko.swordPriority,
                x = swordX,
                y = swordY,
                sceneCoords = true,
                centered = true,
                sourceX = 0,
                sourceY = height*frame,
                sourceWidth = width,
                sourceHeight = height,
                width = width,
                height = height,
            }
        end
        
    end

    -- Drawing a prediction map
    if data.charge <= 0 or not data.keepMeCoach then return end

    local mxdf = reiko.chargeMax-reiko.chargeTime
    local gradient = (data.charge-reiko.chargeTime)/mxdf
    local speed = math.lerp(reiko.swordSpeed,reiko.swordSpeedMax,math.clamp(gradient))
    local speedX = speed*p.direction
    local speedY = -speed

    if p.keys.up then
        speedX = speedX/2
        speedY = speedY*1.5
    elseif p.keys.down then
        speedY = speedY/2
        speedX = speedX*1.5
    end

    speedX = speedX+p.speedX*reiko.swordSpeedXMultiplier
    speedY = speedY+p.speedY*reiko.swordSpeedYMultiplier
    local color = Color.red

    if gradient >= 1 then
        color = Color.yellow
    elseif gradient > 0 then
        color = Color.orange
    end

    local sWidth = reiko.swordWidth
    local sHeight = reiko.swordHeight

    local dodip = vector(p.centerX,p.y)

    -- Look at me draw the predictable curve
    for i = 1, reiko.swordDots*reiko.swordDotFreq do

        local spedY = speedY

        local x = p.centerX
        local y = p.y

        for j = 1, i do
            spedY = spedY + reiko.swordGrav
            x = x + speedX
            y = y + spedY
        end

        local breakTime = false

        local golor = Color(color.r,color.g,color.b,color.a*math.clamp(1-i/(reiko.swordDots*reiko.swordDotFreq))*math.clamp(data.charge/reiko.chargeTime))

        --if (spedY > 0) then
        --    golor = Color.cyan
        --end

        if reiko.swordHarm and (reiko.swordHarmThrough or not data.returning) then
            for _,n in NPC.iterateIntersecting(x-sWidth/2,y-sHeight/2,x+sWidth/2,y+sHeight/2) do
                if n.isValid and not (n.friendly or n.isGenerator or n.isHidden) then
                    local coined = false
                    if n.id ~= 465 and NPC.config[n.id].isinteractable and not NPC.config[n.id].iscollectablegoal then
                        if n.data.rinkaYoink or ((reiko.swordGrab or reiko.swordCoins) and NPC.config[n.id].iscoin and reiko.swordCoins) then
                            coined = true
                        end
                    end
                    if not coined then
                        breakTime = true
                        break
                    end
                end
            end
        end

        if (reiko.swordHit or reiko.swordSmash) and not breakTime then
            for _,b in Block.iterateIntersecting(x-sWidth/2,y-sHeight/2,x+sWidth/2,y+sHeight/2) do
                if b.isValid and blockutils.hiddenFilter(b) then
                    local bonfig = Block.config[b.id]
                    --if golor == Color.cyan then
                    --    if (y < b.y) then
                    --        golor = Color.blue
                    --    end
                    --elseif (y < b.y) then
                    --    golor = Color.green
                    --end
                    if (((spedY > 0) and (y < b.y)) or not (bonfig.semisolid or bonfig.sizable)) and not bonfig.passthrough then
                        breakTime = true
                        break
                    end
                end
            end
        end

        if dodip then
            --if breakTime then
            --    golor.a = golor.a/2
            --end
            Graphics.drawLine{
                start = vector(x,y),
                stop = dodip,
                color = golor,
                priority = reiko.swordPriority,
                sceneCoords = true,
            }
        end

        if breakTime then
            golor.a = color.a
            for j = -1,1,2 do
                Graphics.drawBox{
                    x = x,
                    y = y,
                    sceneCoords = true,
                    centered = true,
                    width = reiko.swordDotRadius*0.75,
                    height = reiko.swordDotRadius*3,
                    color = golor,
                    priority = reiko.swordPriority,
                    rotation = 45*j,
                }
            end
            break
        end

        if i % reiko.swordDotFreq == 0 then
            Graphics.drawCircle{
                x = x,
                y = y,
                sceneCoords = true,
                radius = reiko.swordDotRadius,
                color = golor,
                priority = reiko.swordPriority,
            }
        end

        dodip = vector(x,y)
    end
end

---@param v NPC
function reiko.onDrawSword(v)
    if v.isHidden or v.despawnTimer <= 0 or not (v.data.rinkaSword and v.data.initialized) then return end

    local data = v.data
    local config = NPC.config[v.id]
    local sprite = reiko.swordGFX

    if not sprite then return end

    npcutils.hideNPC(v)

    local frame = data.frame

	if reiko.swordFramestyle ~= 0 and v.direction > 0 then
		frame = frame + reiko.swordFrames
	end
	if reiko.swordFramestyle == 2 and v.heldIndex ~= 0 then
		frame = frame + reiko.swordFrames*2
	end
    local frames = reiko.swordFrames*2^reiko.swordFramestyle

    local width = sprite.width
    local height = sprite.height/frames

    Graphics.drawBox{
        texture = sprite,
        priority = reiko.swordPriority,
        x = v.centerX,
        y = v.centerY,
        sceneCoords = true,
        centered = true,
        sourceX = 0,
        sourceY = height*frame,
        sourceWidth = width,
        sourceHeight = height,
        width = width,
        height = height,
    }
end

function reiko.onDraw()
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == reiko.character then
            reiko.onDrawPlayer(p)
        end
    end
end

return reiko