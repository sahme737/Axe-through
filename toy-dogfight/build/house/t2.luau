local r=require("@lune/roblox"); local V,C=r.Vector3,r.CFrame
print("id",C.new().LookVector, C.new():VectorToWorldSpace(V.new(0,0,-1)))
for _,t in {V.new(0,0,-1),V.new(1,0,0),V.new(1,2,3)} do
 local c=C.lookAt(V.zero,t); print(t.Unit,"look",c.LookVector,"-z",c:VectorToWorldSpace(V.new(0,0,-1)),"right",c.RightVector,"up",c.UpVector, c:GetComponents())
 local d=C.new(V.zero,t); print("  new",d.LookVector)
end
print(C.fromMatrix(V.zero,V.xAxis,V.yAxis,V.zAxis).LookVector)
print(C.Angles(0,math.pi/2,0).LookVector, C.Angles(0.1,0.2,0.3).LookVector, C.Angles(.1,.2,.3):VectorToWorldSpace(V.new(0,0,-1)))
print((C.Angles(0,math.pi/2,0)*V.new(1,0,0)), C.Angles(.1,.2,.3).RightVector, C.Angles(.1,.2,.3)*V.xAxis)
print(V.new(1,0,0):Angle(V.new(0,0,1)))
