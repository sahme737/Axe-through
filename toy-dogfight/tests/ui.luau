--!nocheck
local Env = require("../tools/ui/env")
local h = Env.new({ quiet = false })
h.bootClient()
h.track(h.state)
h.push()
h.step(1/60, 30)
print("booted", #h.gui:GetChildren(), #h.errors)
