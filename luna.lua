function onStart()
    Graphics.setMainFramebufferSize(960,540)
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end

function onCameraUpdate()
    camera.width, camera.height = Graphics.getMainFramebufferSize()
end