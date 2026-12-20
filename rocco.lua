local rocco = {}

-- Basegame character
---@type CharacterType
rocco.character = CHARACTER_PEACH

-- Identification for the character data and path of the assets
---@type string
rocco.id = "rocco"

local afterimages

pcall(function ()
	afterimages = require("afterimages")
end)

function rocco.onInitAPI()
    registerEvent(rocco,"onTick")
    registerEvent(rocco,"onTickEnd")
    registerEvent(rocco,"onDraw")

    registerEvent(rocco,"onNPCHarm")
end

--Loads an img from the rocco.id directory. Will also attempt to load from a regular place if it can't find it in the directory
---@param str string
---@return LuaImageResource?
local function loadimg(str)
    if not str then return end
    str = tostring(str)
    local trylist = {rocco.id.."/"..str..".png",rocco.id.."/"..str,str..".png",str}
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
	local trylist = {rocco.id.."/"..thing,"sfx/"..thing,"resources/"..thing,thing}
    for _,t in ipairs(trylist) do
        local try = Misc.resolveSoundFile(t)
        if try then
            return SFX.open(try)
        end
    end
end

-- Initializes rocco's data
---@param p Player
local function initialize(p)
    if type(p.data.rinka) ~= "table" then
        p.data.rinka = {}
    end
    local data = p.data.rinka
    -- If the character data has been initialized
    data.initialized = true

    -- The character ID
    data.character = rocco.id

    -- Hover battery
    data.hoverTimer = 0

    -- If the player is hovering
    data.hovering = false

    -- If the player is dashing
    data.dashing = false

    -- Timer for dash
    data.dashTimer = 0

    -- Direction of the dash
    data.dashDirection = vector(0,0)

    -- If the player has touched the ground
    data.grounded = true

    -- list of NPCs that have been hit by the dash
    data.hitList = {}
end

-- How much hover time is there when you first hover
---@type integer
rocco.hoverTime = 80

-- How much the hover waves
---@type number
rocco.hoverWave = 1

-- How small is the frequency of hover waving
---@type number
rocco.hoverFreq = 8

-- SFX that plays when the hover's just abouta hover
---@type string|integer|Mix_Chunk?
rocco.hoverPlaySFX = 41

-- SFX that plays when the hover's stopped prematurely
---@type string|integer|Mix_Chunk?
rocco.hoverPauseSFX = openPossibleSound("nitro-bounce-1.ogg")

-- SFX that plays when the hover's lost all its hove
---@type string|integer|Mix_Chunk?
rocco.hoverStopSFX = openPossibleSound("nitro-bounce-3.ogg")

-- SFX that plays when you dash
---@type string|integer|Mix_Chunk?
rocco.dashSFX = 33

-- Jetpack Icon
---@type LuaImageResource?
rocco.jetpackIconGFX = loadimg("jetpack-icon")

-- Dash indication right on top of the jetpack bar
---@type LuaImageResource?
rocco.dashBar = loadimg("dash-bar")

-- Jetpack Bar Fill
---@type LuaImageResource?
rocco.jetpackBar = loadimg("jetpack-bar")

-- Jetpack Bar Background
---@type LuaImageResource?
rocco.jetpackBarBG = loadimg("jetpack-bar-bg")

-- Position of the Jetpack HUD on the screen (negative numbers wrap around)
---@type Vector2
rocco.jetpackHudPos = vector(48,-16)

-- Jetpack Icon Offset
---@type Vector2
rocco.jetpackIconOffset = vector(-20,-8)

-- How much hover a dash costs.
---@type integer
rocco.dashCost = 32

-- How much hover is lost when you stop early
---@type integer
rocco.hoverLoss = 16

-- Priority of the jetpack HUD
---@type number
rocco.hudPriority = -5

-- If the player can move vertically while jetpacking
---@type boolean
rocco.verticalJetpack = true

-- If the player dash vertically
---@type boolean
rocco.verticalDash = true

-- If the player can dash while grounded
---@type boolean
rocco.groundDash = false

-- How long a dash lasts
---@type integer
rocco.dashTime = 16

-- Speed of a dash
---@type number
rocco.dashSpeed = 6.7

-- How often do afterimages appear for the coin (if applicable)
---@type integer
rocco.afterspeed = 4

-- Color of the afterimage (if applicable)
---@type Color
rocco.aftercolor = Color.cyan

-- Lifetime of the afterimage (if applicable)
---@type integer
rocco.afterlifetime = 32

-- A list of intangible blocks
---@type table<number>
rocco.intangibleBlocks = {687, 1283, 1284, 1285, 1286, 1287, 1288, 1289, 1290, 1291}

-- If rocco's dashes can harm enemies. It can also be the harm type to inflict on them.
---@type boolean|integer
rocco.dashCanHarm = false

-- If rocco's dashes can hit blocks
---@type boolean
rocco.dashCanHit = true

-- If rocco's dashes can destroy applicable blocks
---@type boolean
rocco.dashCanSmash = false

-- If rocco can hurt enemies by jumping
---@type boolean
rocco.jumpHarm = false

-- If rocco will still continue to dash even if they've got no more speed
---@type boolean
rocco.continuousDash = false

local function playTheSFX(thing)
    if thing then
        return SFX.play(thing)
    end
end

local muteSpinJump = false

-- A function that runs for every player that has the rocco character
---@param p Player
function rocco.onTickPlayer(p)
    -- Initialize data if we need to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= rocco.id then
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

        data.dashTimer = data.dashTimer - 1
        -- Initiating a dash
        if p.mount == 0 and (rocco.groundDash or not p:isOnGround()) and p.keys.altJump == KEYS_PRESSED and data.hoverTimer >= rocco.dashCost and not p.isSpinJumping then
            data.hoverTimer = data.hoverTimer - rocco.dashCost
            data.dashTimer = rocco.dashTime
            playTheSFX(rocco.dashSFX)
            local door = vector(0,0)
            if rocco.verticalDash and (p.keys.up or p.keys.down) then
                if p.keys.up then
                    door.y = -1
                else
                    door.y = 1
                end
            end

            if p.keys.left or p.keys.right then
                if p.keys.right then
                    door.x = 1
                else
                    door.x = -1
                end
            end

            if door.x == 0 and door.y == 0 then
                door.x = p.direction
            elseif door.x ~= 0 and door.y ~= 0 then
                door.x = (door.x*math.sqrt(2))/2
                door.y = (door.y*math.sqrt(2))/2
            end

            data.dashDirection.x = door.x
            data.dashDirection.y = door.y

            p.speedX = data.dashDirection.x*rocco.dashSpeed
            p.speedY = data.dashDirection.y*rocco.dashSpeed
        end

        -- Checking if we're dashing
        if data.dashTimer <= 0 or (math.abs(p.speedX) <= 0.1 and math.abs(p.speedY) <= 0.1 and not rocco.continuousDash) then
            data.dashing = false
        else
            data.dashing = true
        end

        if data.dashing then
            p.keys.run = false
            p.keys.altRun = false

            data.hovering = false
            data.grounded = false
            -- This also turns off gravity
            p:mem(0x3A,FIELD_WORD,1)

            p.speedX = data.dashDirection.x*rocco.dashSpeed
            p.speedY = data.dashDirection.y*rocco.dashSpeed

            -- No nonsense in the air, okay?
            p:mem(0x11E,FIELD_BOOL,false)
            p:mem(0x120,FIELD_BOOL,false)

            if rocco.dashCanHarm then
                local carm = tonumber(rocco.dashCanHarm) or HARM_TYPE_NPC
                for _,v in NPC.iterateIntersecting(p.x+p.speedX,p.y+p.speedY,p.right+p.speedX,p.bottom+p.speedY) do
                    if v.isValid and not (v.isHidden or v.friendly or v.isGenerator) then
                        if (not data.hitList[v.idx]) and not NPC.config[v.id].isinteractable then
                            data.combo = v:harm(carm,nil,data.combo)
                            data.hitList[v.idx] = true
                        end
                    end
                end
            end

            if (rocco.dashCanHit or rocco.dashCanSmash) then
                local canTechnicallyHit = table.map(rocco.intangibleBlocks)
                local bouncedX = (p.speedX == 0)
                local bouncedY = (p.speedY == 0)
                for _,b in Block.iterateIntersecting(p.x+p.speedX,p.y+p.speedY,p.right+p.speedX,p.bottom+p.speedY) do
                    if b.isValid and not (b.isHidden or b.invisible or b:mem(0x5A,FIELD_BOOL) or Block.SIZEABLE_MAP[b.id]) then
                        local config = Block.config[b.id]
                        if rocco.dashCanSmash and (config.smashable == 3 or config.smashable == 2) and b.contentID == 0 then
                            b:remove(true)
                        else
                            b:hit(false,p)
                        end

                        if not (canTechnicallyHit[b.id] or (config.smashable == 3 and rocco.dashCanSmash)) then
                            SFX.play(3)
                            if rocco.bounceBack or (bouncedX and bouncedY) then
                                break
                            end
                        end
                    end
                end
            end
        else
            data.hitList = {}
            if not data.grounded then
                p:mem(0x11E,FIELD_BOOL,false)
                p:mem(0x120,FIELD_BOOL,false)
            end
            data.dashTimer = 0
            -- Jetpack logic
            if p:isOnGround() or p:isUnderwater() or p:isClimbing() or p.mount ~= 0 then -- I'm on the ground, forget about me. I can't hover
                data.grounded = true
                if data.hovering then
                    playTheSFX(rocco.hoverPauseSFX)
                    data.hovering = false
                end
                data.hoverTimer= rocco.hoverTime
            elseif p.keys.jump == KEYS_PRESSED and data.hoverTimer > 0 and not (data.hovering or p.keys.altJump == KEYS_PRESSED or p.isSpinJumping) then -- Let's do a hoverringgggg
                data.hovering = true
                p.speedY = -math.abs(defines.player_grav*10)
                playTheSFX(rocco.hoverPlaySFX)
            elseif data.hovering then -- Hovering all over da place
                data.grounded = false
                if data.hoverTimer> 0 then
                    p:mem(0x11E,FIELD_BOOL,false)
                    p:mem(0x120,FIELD_BOOL,false)
                    if p.keys.jump == KEYS_PRESSED then
                        data.hovering = false
                        data.hoverTimer= data.hoverTimer-rocco.hoverLoss
                        playTheSFX(rocco.hoverPauseSFX)
                    end
                    -- Turns off gravity
                    p:mem(0x3A,FIELD_WORD,1)
                    p.speedY = --[[(lunatime.tick() % 2) - 0.5]] math.cos((rocco.hoverTime-data.hoverTimer)/rocco.hoverFreq)*rocco.hoverWave
                    data.hoverTimer= data.hoverTimer- 1
                    if data.hoverTimer<= 0 then
                        playTheSFX(rocco.hoverStopSFX)
                        data.hovering = false
                    end
                end

                -- No nonsense in the air, kay?
                p:mem(0x11E,FIELD_BOOL,false)
                p:mem(0x120,FIELD_BOOL,false)
            end
        end
    else
        data.hovering = false
        data.dashing = false
    end

    data.hoverTimer = math.max(data.hoverTimer,0)
    data.dashTimer = math.max(data.dashTimer,0)

    if p.character == CHARACTER_PEACH then
        -- Full control over the hover = disabling the basegame hover
        p:mem(0x1A,FIELD_BOOL,false)
        -- Setting the basegame memory offset just cause we can :3
        if data.hovering then
            p:mem(0x1C,FIELD_WORD,math.ceil(data.hoverTimer))
        else
            p:mem(0x1C,FIELD_WORD,0)
        end
    end
end

function rocco.onTick()
    if muteSpinJump then
        Audio.sounds[33].muted = false
    end
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == rocco.character then
            rocco.onTickPlayer(p)
        end
    end
end

-- A function that runs for every player that has the rocco character
---@param p Player
function rocco.onTickEndPlayer(p)
    -- Initialize data if we have to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= rocco.id then
        initialize(p)
    end
    local data = p.data.rinka

    if data.dashing and lunatime.tick() % rocco.afterspeed == 0 then
        afterimages.create(p, rocco.afterlifetime, rocco.aftercolor, false, -30)
    end
end

function rocco.onTickEnd()
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == rocco.character then
            rocco.onTickEndPlayer(p)
        end
    end
end

-- A function that runs for every player that has the rocco character
---@param p Player
function rocco.onDrawPlayer(p)
    if p:isDead() then return end

    -- Initialize data if we want to
    if type(p.data.rinka) ~= "table" or p.data.rinka.character ~= rocco.id then
        initialize(p)
    end
    local data = p.data.rinka

    --Text.print(data.dashTimer,100,100)

    local x = rocco.jetpackHudPos.x
    local y = rocco.jetpackHudPos.y

    local scening = false
    local s = 2
    local centered = false

    local frac = math.clamp(data.hoverTimer/rocco.hoverTime)
    local frac2 = math.clamp((data.hoverTimer-rocco.hoverLoss)/rocco.hoverTime)
    local frash = math.clamp(data.dashTimer/rocco.dashTime)
    local xo = 0
    local ox = 0
    local owo = 0
    local xox = 0
    local yoy = 0

    if #Player.get() > 1 then
        scening = true
        centered = true
        x = p.x
        y = p.y
        s = 1
        xo = rocco.jetpackBar.width*frac*s
        ox = rocco.jetpackBar.width*frac2*s
        owo = rocco.jetpackBar.width*frash*s
        xox = rocco.jetpackBar.width*s
        yoy = rocco.jetpackBar.height*s
    else
        if x < 0 then
            x = camera.width+x-rocco.jetpackBarBG.width
        end
        if y < 0 then
            y = camera.height+y-rocco.jetpackBarBG.height
        end
    end

    -- Icon
    if not scening then
        Graphics.drawBox{
            texture = rocco.jetpackIconGFX,
            x = x+rocco.jetpackIconOffset.x*s,
            y = y+rocco.jetpackIconOffset.y*s,
            sourceX = 0,
            sourceY = 0,
            sourceWidth = rocco.jetpackIconGFX.width,
            sourceHeight = rocco.jetpackIconGFX.height,
            width = rocco.jetpackIconGFX.width*s,
            height = rocco.jetpackIconGFX.height*s,
            priority = rocco.hudPriority,
            centered = centered,
            sceneCoords = scening,
        }
    end

    -- Bar BG
    Graphics.drawBox{
        texture = rocco.jetpackBarBG,
        x = x,
        y = y,
        sourceX = 0,
        sourceY = 0,
        sourceWidth = rocco.jetpackBarBG.width,
        sourceHeight = rocco.jetpackBarBG.height,
        width = rocco.jetpackBarBG.width*s,
        height = rocco.jetpackBarBG.height*s,
        priority = rocco.hudPriority,
        centered = centered,
        sceneCoords = scening,
    }

    -- Jetpack Bar

    local jbh = 1
    if data.hovering then
        jbh = 0.5
    end

    Graphics.drawBox{
        texture = rocco.jetpackBar,
        x = x-xo/2,
        y = y,
        sourceX = 0,
        sourceY = 0,
        sourceWidth = rocco.jetpackBar.width*frac,
        sourceHeight = rocco.jetpackBar.height,
        width = rocco.jetpackBar.width*s*frac,
        height = rocco.jetpackBar.height*s,
        priority = rocco.hudPriority,
        centered = centered,
        sceneCoords = scening,
        color = Color(1,jbh,jbh),
    }

    if data.dashing then
        Graphics.drawBox{
            texture = rocco.dashBar,
            x = x-owo/2,
            y = y,
            sourceX = 0,
            sourceY = 0,
            sourceWidth = rocco.dashBar.width*frash,
            sourceHeight = rocco.dashBar.height,
            width = rocco.dashBar.width*s*frash,
            height = rocco.dashBar.height*s,
            priority = rocco.hudPriority,
            centered = centered,
            sceneCoords = scening,
        }
    elseif data.hovering then
        Graphics.drawBox{
            texture = rocco.jetpackBar,
            x = x-ox/2,
            y = y,
            sourceX = 0,
            sourceY = 0,
            sourceWidth = rocco.jetpackBar.width*frac2,
            sourceHeight = rocco.jetpackBar.height,
            width = rocco.jetpackBar.width*s*frac2,
            height = rocco.jetpackBar.height*s,
            priority = rocco.hudPriority,
            centered = centered,
            sceneCoords = scening,
        }
    end


    -- Thing that tells you where you can jetpack
    Graphics.drawBox{
        x = (x-xox/2)+rocco.jetpackBar.width*(rocco.dashCost/rocco.hoverTime)*s,
        y = y-yoy/2,
        width = 2*s,
        height = rocco.jetpackBar.height,
        priority = rocco.hudPriority,
        centered = centered,
        sceneCoords = scening,
    }
end

function rocco.onDraw()
    for _,p in ipairs(Player.get()) do
        if p.isValid and p.character == rocco.character then
            rocco.onDrawPlayer(p)
        end
    end
end

-- Executes when the NPC `v` gets harmed by `r` reason. It also gives the eventToken `e` and the culprit `n`
---@param e EventToken
---@param v NPC
---@param r number
---@param n Player|NPC|nil
function rocco.onNPCHarm(e,v,r,n)
    if n and (type(n.data.rinka) == "table") and n.data.rinka.character == rocco.id and (r == HARM_TYPE_JUMP or r == HARM_TYPE_SPINJUMP) then
        if not rocco.jumpHarm then
            SFX.play(2).volume = 0.5
            e.cancelled = true
        end
        local data = n.data.rinka
        if data.dashing and not rocco.continuousDash then
            data.dashing = false
            data.dashTimer = 0
        end
    end
end

return rocco