function onStart()
    Graphics.setMainFramebufferSize(800,600)
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end

function onCameraUpdate()
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end