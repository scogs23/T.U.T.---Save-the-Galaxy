local playerManager = require("playerManager")

local rocco = require("rocco")
rocco.character = CHARACTER_PEACH
local reiko = require("reiko")
reiko.character = CHARACTER_LUIGI
--local ringo = require("reiko")
--ringo.character = CHARACTER_MARIO

function onStart()
    Graphics.setMainFramebufferSize(800,600)
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end

function onCameraUpdate()
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end