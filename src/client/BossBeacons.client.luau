-- Marcadores de BOSS / MINI BOSS: mostra somente os chefes do mapa em que o jogador esta.
-- O servidor publica em cada marcador: Region (Sakura/Lava/Inferno/Sky) e Alive.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

local function refresh()
	local folder = Workspace:FindFirstChild("BossBeacons")
	if not folder then
		return
	end
	local here = localPlayer:GetAttribute("CurrentRegion") or "Sakura"
	for _, marker in ipairs(folder:GetChildren()) do
		local tag = marker:FindFirstChild("BossNameTag")
		if tag then
			local want = marker:GetAttribute("Alive") ~= false and marker:GetAttribute("Region") == here
			if tag.Enabled ~= want then
				tag.Enabled = want
			end
		end
	end
end

while true do
	refresh()
	task.wait(0.5)
end
