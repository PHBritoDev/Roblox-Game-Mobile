-- Lista de administradores (somente servidor; nunca replicada ao cliente).
-- Regras:
--  * USER_IDS: lista EXPLICITA de UserIds autorizados. Adicione aqui apenas ids confirmados pelo dono.
--  * Dono da experiencia: em experiencias de usuario, game.CreatorId identifica o dono com seguranca.
--  * Studio: em arquivo local nao publicado (CreatorId 0) so quem abriu o Studio esta no servidor de teste.
local RunService = game:GetService("RunService")

local AdminAllowlist = {}

local USER_IDS = {
	-- [123456789] = true, -- exemplo: adicionar somente ids confirmados
}

function AdminAllowlist.isAdmin(player: Player): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false
	end
	if USER_IDS[player.UserId] then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId ~= 0 and player.UserId == game.CreatorId then
		return true
	end
	if RunService:IsStudio() and game.CreatorId == 0 then
		return true
	end
	return false
end

return AdminAllowlist
