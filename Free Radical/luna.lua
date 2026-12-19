local playerManager = require("playerManager")

local rocco = require("rocco")
rocco.character = CHARACTER_PEACH
-- Not sure if this is necessary
--playerManager.overrideCharacterLib(rocco.character,rocco)

function onStart()
    Graphics.setMainFramebufferSize(800,600)
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end

function onCameraUpdate()
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end