local A={}
function A.isAdmin(p)
 return typeof(p)=="Instance" and p:IsA("Player") and game.CreatorType==Enum.CreatorType.User and p.UserId==game.CreatorId and p.UserId==2645424268
end
return A