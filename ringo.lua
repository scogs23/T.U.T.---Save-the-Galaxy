local ringo = {}

local walljump = require("anotherwalljump")

walljump.canHoldItem = false
walljump.allowSpinjump = false

-- Basegame character
---@type CharacterType
ringo.character = CHARACTER_MARIO

-- Identification for the character data and path of the assets
---@type string
ringo.id = "ringo"

local afterimages

pcall(function ()
	afterimages = require("afterimages")
end)

function ringo.onInitAPI()
    registerEvent(ringo,"onStart")

    registerEvent(ringo,"onTick")
    registerEvent(ringo,"onTickEnd")
    registerEvent(ringo,"onDraw")

end

function ringo.onStart()
    walljump.registerCharacter(ringo.character)
end

--Loads an img from the ringo.id directory. Will also attempt to load from a regular place if it can't find it in the directory
---@param str string
---@return LuaImageResource?
local function loadimg(str)
    if not str then return end
    str = tostring(str)
    local trylist = {ringo.id.."/"..str..".png",ringo.id.."/"..str,str..".png",str}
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
	local trylist = {ringo.id.."/"..thing,"sfx/"..thing,"resources/"..thing,thing}
    for _,t in ipairs(trylist) do
        local try = Misc.resolveSoundFile(t)
        if try then
            return SFX.open(try)
        end
    end
end

-- Initializes ringo's data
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
    data.character = ringo.id

    -- speed used for wall climbing
    data.speedY = 0

    -- How much superjump charge do you have
    data.charge = 0

    -- How many squeezes have you achieved
    data.squeezes = 0

    -- If you're currently superjumping
    data.superJumping = false

    -- Combo for NPC damage when super jumping
    data.combo = 0

    -- list of NPCs that have been hit by the
    data.hitList = {}

    -- Timer for stalling
    data.stallTimer = 0

    -- How many times have you stalled in the air
    data.stallTimes = 0
end

local function playTheSFX(thing)
    if thing then
        return SFX.play(thing)
    end
end

-- If the player can climb in the first place
---@type boolean
ringo.canClimb = true

-- The acceleration of climbing
---@type number
ringo.climbAccel = 0.1

-- The maximum speed achievable when climbing walls
---@type number
ringo.climbSpeed = 3

-- The speed of a super jump
---@type number
ringo.superJumpSpeed = -12

-- How many frames does a superjump last
---@type integer
ringo.superJumpHeight = 32

-- SFX that plays when you preform a superjump
---@type string|integer|Mix_Chunk?
ringo.superJumpSFX = openPossibleSound("superjump")

-- SFX that plays when you charge up a super jump
---@type string|integer|Mix_Chunk?
ringo.chargeSFX = openPossibleSound("superjump_set1")

-- SFX that plays when you first charge your super jump
---@type string|integer|Mix_Chunk?
ringo.chargeSFX1 = openPossibleSound("superjump_set1") or ringo.chargeSFX

-- SFX that plays when you reach the first squeeze charging
---@type string|integer|Mix_Chunk?
ringo.chargeSFX2 = openPossibleSound("superjump_set2") or ringo.chargeSFX1

-- SFX that plays when you reach the second squeeze charging
---@type string|integer|Mix_Chunk?
ringo.chargeSFX3 = openPossibleSound("superjump_set3") or ringo.chargeSFX2


-- SFX that plays when you reach the third squeeze charging
---@type string|integer|Mix_Chunk?
ringo.chargeSFX4 = ringo.chargeSFX4

-- SFX that plays when you reach the fourth squeeze charging
---@type string|integer|Mix_Chunk?
ringo.chargeSFX5 = ringo.chargeSFX5

-- This can go on for as many squeezes as you want

-- How much time does it take to charge a single squeeze
---@type integer
ringo.chargeSpeed = 23

-- How many squeezes after the first one must you preform in order to do a superjump
---@type integer
ringo.squeezes = 2

-- SFX that plays when you stall
---@type string|integer|Mix_Chunk?
ringo.stallSFX = openPossibleSound("twirl")

-- If ringo's super jump can harm enemies. It can also be the harm type to inflict on them.
---@type boolean|integer
ringo.superJumpHarm = true

-- If a super jump can hit blocks
---@type boolean
ringo.superJumpHit = true

-- If a super jump can smash blocks
---@type boolean
ringo.superJumpSmash = true

-- How long it takes after a stall before you're allowed to stall again
---@type integer
ringo.stallCooldown = 20

-- How much speed per squeeze does a non-fully charged up super jump have
---@type number
ringo.preSuperJumpSpeed = 3.5

-- How long a stall lasts
---@type integer
ringo.stallTime = 12

local muteSpinJump = false

-- p.keys.down :P
ringo.forceDownKey = {}

-- A function that runs for every player that has the ringo character
---@param p Player
function ringo.onTickPlayer(p)
    -- Initialize data if we need to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= ringo.id then
        initialize(p)
    end
    local data = p.data.rinka

    p.isSpinJumping = false

    if p.forcedState == FORCEDSTATE_NONE and not p:isDead() then
        -- NO SPINJUMPING ON MY WATCH!
        if p.character ~= CHARACTER_PEACH and p.character ~= CHARACTER_LINK and p.mount == 0 and p.keys.altJump == KEYS_PRESSED and p:isOnGround() and not (p:isUnderwater() or p:isClimbing()) then
            Audio.sounds[33].muted = true
            muteSpinJump = true
            SFX.play(1)
            p:mem(0x11C, FIELD_WORD, defines.jumpheight)
        end

        if walljump.isWallSliding(p) == 0 then
            data.speedY = 0
            local charging = false
            local skipSuperCheck = false
            if p:isOnGround() and p.mount == 0 then
                -- Getting down, come on!
                if p.keys.down  and not (p.keys.jump or p.keys.altJump or p.slidingOnSlope) then
                    charging = true
                    p.speedX = 0
                    p.keys.right = false
                    p.keys.left = false
                    data.charge = data.charge + 1
                    p.keys.down = false
                    if data.charge >= ringo.chargeSpeed and data.squeezes < ringo.squeezes then
                        data.squeezes = data.squeezes+1
                        data.charge = 0
                    end
                    if data.storeSqueeze ~= data.squeezes then
                        data.storeSqueeze = data.squeezes
                        playTheSFX(ringo["chargeSFX"..tostring(data.squeezes+1)] or ringo.chargeSFX)
                    end
                else
                    data.storeSqueeze = -1
                    if data.squeezes >= ringo.squeezes then
                        data.charge = ringo.superJumpHeight
                        playTheSFX(ringo.superJumpSFX)
                        data.superJumping = true
                        skipSuperCheck = true
                    elseif data.charge > 0 and not data.superJumping then
                        SFX.play(1)
                        p.speedY = -(data.squeezes+1)*ringo.preSuperJumpSpeed
                        data.charge = 0
                    end
                    data.squeezes = 0
                end
            else
                data.squeezes = 0
            end

            if (p.speedY > ringo.superJumpSpeed+defines.player_grav*1.5) and not skipSuperCheck then
                data.superJumping = false
                if not charging then
                    data.charge = 0
                end
            end

            if data.superJumping then
                p.keys.run = false
                p.keys.altRun = false
                p.keys.down = false
                p.keys.jump = false
                p.keys.altJump = false
                p.speedX = math.clamp(p.speedX,-1,1)
                data.charge = data.charge - 1
                if data.charge > 0 then
                    p.speedY = ringo.superJumpSpeed
                else
                    data.charge = 0
                end

                if ringo.superJumpHarm then
                    local carm = tonumber(ringo.superJumpHarm) or HARM_TYPE_NPC
                    --Checks if the player's touching
                    for _,v in NPC.iterateIntersecting(p.x+p.speedX,p.y+p.speedY,p.right+p.speedX,p.centerY+p.speedY) do
                        if v.isValid and not (v.isHidden or v.friendly or v.isGenerator) then
                            if (not data.hitList[v.idx]) and not NPC.config[v.id].isinteractable then
                                data.combo = v:harm(carm,nil,data.combo)
                                data.hitList[v.idx] = true
                            end
                        end
                    end
                end

                if ringo.superJumpHit or ringo.superJumpSmash then
                    for _,b in Block.iterateIntersecting(p.x+p.speedX,p.y+p.speedY,p.right+p.speedX,p.centerY+p.speedY) do
                        if b.isValid and not (b.isHidden or b.invisible or b:mem(0x5A,FIELD_BOOL) or Block.SIZEABLE_MAP[b.id]) then
                            local config = Block.config[b.id]
                            if ringo.superJumpSmash and (config.smashable == 3 or config.smashable == 2) and b.contentID == 0 then
                                b:remove(true)
                            elseif ringo.superJumpHit then
                                b:hit(false,p)
                            end
                        end
                    end
                end
                data.stallTimes = 0
            else
                data.combo = 0
                data.hitList = {}

                local stallNow = false

                if p:isOnGround() or p:isUnderwater() or p:isClimbing() then
                    data.stallTimer = 0
                    data.stallTimes = 0
                elseif data.stallTimer <= 0 and p.keys.altJump == KEYS_PRESSED then
                    data.stallTimer = ringo.stallCooldown+ringo.stallTime
                    playTheSFX(ringo.stallSFX)
                    data.stallTimes = data.stallTimes + 1
                    p.speedY = math.min(p.speedY/2,0.25*(math.max(data.stallTimes,2)/2))
                    stallNow = true
                end

                if data.stallTimer > 0 then
                    -- stalling!
                    if data.stallTimer > ringo.stallCooldown and not stallNow then
                        p.speedY = math.min(p.speedY-defines.player_grav/2,0.5*(math.max(data.stallTimes,2)/2))
                    end
                end
            end
        else -- I'm climbing here!
            --data.stallTimes = 0
            data.stallTimer = ringo.stallCooldown
            data.combo = 0
            data.hitList = {}
            data.storeSqueeze = -1
            data.charge = 0
            data.squeezes = 0
            data.superJumping = false

            local down = ringo.forceDownKey[p.idx]

            if down == nil then
                down = p.rawKeys.down
            end

            if ringo.canClimb then
                --No gravity
                p:mem(0x3A,FIELD_WORD,1)

                if p.keys.up then
                    data.speedY = data.speedY-ringo.climbAccel
                elseif down then
                    data.speedY = data.speedY+ringo.climbAccel
                else
                    if data.speedY < 0 then
                        data.speedY = data.speedY+ringo.climbAccel*3
                        if data.speedY > 0 then
                            data.speedY = 0
                        end
                    elseif data.speedY > 0 then
                        data.speedY = data.speedY-ringo.climbAccel*3
                        if data.speedY < 0 then
                            data.speedY = 0
                        end
                    end
                end

                data.speedY = math.clamp(data.speedY,-ringo.climbSpeed,ringo.climbSpeed)

                p.speedY = data.speedY
            end
        end
    else
        data.stallTimer = 0
        data.charge = 0
        data.squeezes = -1
        data.superJumping = false
        data.speedY = 0
        data.storeSqueeze = -1
        data.combo = 0
        data.hitList = {}
        data.stallTimes = 0
    end

    data.charge = math.clamp(data.charge,0,math.max(ringo.superJumpHeight,ringo.chargeSpeed))

    data.stallTimer = math.max(data.stallTimer-1,0)

    if p.character == CHARACTER_PEACH then
        -- Full control over the hover = disabling the basegame hover
        p:mem(0x1A,FIELD_BOOL,false)
        p:mem(0x1C,FIELD_WORD,0)
    end
end

function ringo.onTick()
    if muteSpinJump then
        Audio.sounds[33].muted = false
    end
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == ringo.character then
            ringo.onTickPlayer(p)
        end
    end
end

-- A function that runs for every player that has the ringo character
---@param p Player
function ringo.onTickEndPlayer(p)
    -- Initialize data if we have to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= ringo.id then
        initialize(p)
    end
    local data = p.data.rinka
end

function ringo.onTickEnd()
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == ringo.character then
            ringo.onTickEndPlayer(p)
        end
    end
    ringo.forceDownKey = {}
end

-- A function that runs for every player that has the ringo character
---@param p Player
function ringo.onDrawPlayer(p)
    if p:isDead() then return end

    -- Initialize data if we want to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= ringo.id then
        initialize(p)
    end
    local data = p.data.rinka

    --Text.print(data.charge,100,80)
    --Text.print(data.squeezes,100,100)
end

function ringo.onDraw()
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == ringo.character then
            ringo.onDrawPlayer(p)
        end
    end
end

return ringo