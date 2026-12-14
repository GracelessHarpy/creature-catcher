--!strict
-- Game passes (one-time, permanent) and developer products (buy again and again).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Monetization = require(Shared.Config.Monetization)

local MonetizationService = {}

-- passKey -> true, cached per player
local owned: { [Player]: { [string]: boolean } } = {}

-- Set by the main script: (player, productKey, purchaseId) -> granted?
local productHandler: ((Player, string, string) -> boolean)? = nil
local passChangedHandler: ((Player) -> ())? = nil

local function passKeyFromId(id: number): string?
	for k, pass in Monetization.GamePasses do
		if pass.Id ~= 0 and pass.Id == id then
			return k
		end
	end
	return nil
end

local function productKeyFromId(id: number): string?
	for k, product in Monetization.Products do
		if product.Id ~= 0 and product.Id == id then
			return k
		end
	end
	return nil
end

function MonetizationService.Init(onProduct: (Player, string, string) -> boolean, onPassChanged: (Player) -> ())
	productHandler = onProduct
	passChangedHandler = onPassChanged

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local k = passKeyFromId(passId)
		if k and owned[player] then
			owned[player][k] = true
			if passChangedHandler then
				passChangedHandler(player)
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player then
			-- They left; Roblox retries next time they join.
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local k = productKeyFromId(receipt.ProductId)
		if not k or not productHandler then
			warn("[Monetization] Unknown product", receipt.ProductId)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local handler = productHandler :: (Player, string, string) -> boolean
		local ok, granted = pcall(handler, player, k, receipt.PurchaseId)
		if ok and granted then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		warn("[Monetization] Failed to grant", k, granted)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

function MonetizationService.LoadPasses(player: Player)
	local result: { [string]: boolean } = {}
	for k, pass in Monetization.GamePasses do
		if pass.Id ~= 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			result[k] = ok and has == true
		end
	end
	owned[player] = result
end

function MonetizationService.Has(player: Player, passKey: string): boolean
	local passes = owned[player]
	return passes ~= nil and passes[passKey] == true
end

function MonetizationService.OwnedList(player: Player): { [string]: boolean }
	return owned[player] or {}
end

function MonetizationService.PromptPass(player: Player, passKey: string)
	local pass = Monetization.GamePasses[passKey]
	if pass and pass.Id ~= 0 then
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	end
end

function MonetizationService.PromptProduct(player: Player, productKey: string)
	local product = Monetization.Products[productKey]
	if product and product.Id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, product.Id)
	end
end

function MonetizationService.Release(player: Player)
	owned[player] = nil
end

return MonetizationService
