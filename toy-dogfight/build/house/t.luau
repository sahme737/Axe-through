local H=require("../../tools/harness")
local h=H.new({}); local L=h.require("Shared/Layout")
local n=#L.Track
for i,p in L.Track do local q=L.Track[i%n+1]; local r=L.Track[(i+1)%n+1]; local a=math.deg((q-p):Angle(r-q)) if a>16 or (q-p).Magnitude>4.8 or (q-p).Magnitude<2.5 then print(i,p,q,a,(q-p).Magnitude) end end
