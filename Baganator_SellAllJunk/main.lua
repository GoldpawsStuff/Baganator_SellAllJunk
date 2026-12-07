--[[

	The MIT License (MIT)

	Copyright (c) 2026 Lars Norberg

	Permission is hereby granted, free of charge, to any person obtaining a copy
	of this software and associated documentation files (the "Software"), to deal
	in the Software without restriction, including without limitation the rights
	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	copies of the Software, and to permit persons to whom the Software is
	furnished to do so, subject to the following conditions:

	The above copyright notice and this permission notice shall be included in all
	copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
	SOFTWARE.

--]]
local addonName, ns = ...

-- Extends the default merchant "Sell All Junk" button to also sell
-- items manually marked in Baganator's Junk category.
local function CollectBaganatorJunkItemIDs()
	local junk = {}
	local config = BAGANATOR_CONFIG
	if not config or not config.Profiles then
		return junk
	end
	local profileName = BAGANATOR_CURRENT_PROFILE or "DEFAULT"
	local profile = config.Profiles[profileName]
	if not profile then
		return junk
	end
	local mods = profile.category_modifications
	local junkMods = mods and mods.default_junk
	local added = junkMods and junkMods.addedItems
	if not added then
		return junk
	end
	for key in pairs(added) do
		local id = tonumber(key:match("^i:(%d+)$"))
		if id then
			junk[id] = true
		end
	end
	return junk
end

local function ForEachBag(callback)
	for bag = 0, NUM_BAG_SLOTS do
		callback(bag)
	end
	-- Reagent bag (Retail/Forever)
	if C_Container.GetContainerNumSlots(5) and C_Container.GetContainerNumSlots(5) > 0 then
		callback(5)
	end
end

local function CollectBaganatorJunkItemIDs()
	local junk = {}
	local config = BAGANATOR_CONFIG
	if not config or not config.Profiles then
		return junk
	end

	local profileName = BAGANATOR_CURRENT_PROFILE
	local profile = profileName and config.Profiles[profileName]
	if not profile then
		-- Fall back to the first profile that actually has data
		for name, p in pairs(config.Profiles) do
			if p and p.category_modifications then
				profileName = name
				profile = p
				break
			end
		end
	end
	if not profile then
		return junk
	end

	local mods = profile.category_modifications
	local junkMods = mods and mods.default_junk
	local added = junkMods and junkMods.addedItems
	if not added then
		return junk
	end

	for key in pairs(added) do
		local id = tonumber(key:match("^i:(%d+)$"))
		if id then
			junk[id] = true
		end
	end
	return junk
end

local function HasSellableBaganatorJunk()
	if not C_AddOns.IsAddOnLoaded("Baganator") then
		return false
	end

	local junkIDs = CollectBaganatorJunkItemIDs()
	if not next(junkIDs) then
		return false
	end

	for bag = 0, NUM_BAG_SLOTS do
		local slots = C_Container.GetContainerNumSlots(bag)
		for slot = 1, slots do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID and junkIDs[itemID] then
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and not info.isLocked and not info.hasNoValue then
					return true
				end
			end
		end
	end

	return false
end

local function HasSellableBaganatorJunk()
	if not C_AddOns.IsAddOnLoaded("Baganator") then
		return false
	end

	local junkIDs = CollectBaganatorJunkItemIDs()
	if not next(junkIDs) then
		return false
	end

	local found = false
	ForEachBag(function(bag)
		if found then return end
		local slots = C_Container.GetContainerNumSlots(bag)
		for slot = 1, slots do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID and junkIDs[itemID] then
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and not info.isLocked and not info.hasNoValue then
					found = true
					return
				end
			end
		end
	end)
	return found
end

local function UpdateSellJunkButton()
	if not MerchantSellAllJunkButton then return end
	if not MerchantFrame or not MerchantFrame:IsShown() then return end

	local hasGray = (C_MerchantFrame and C_MerchantFrame.GetNumJunkItems and C_MerchantFrame.GetNumJunkItems() or 0) > 0
	local hasCustom = HasSellableBaganatorJunk()
	local shouldEnable = hasGray or hasCustom

	MerchantSellAllJunkButton:SetEnabled(shouldEnable)
	if MerchantSellAllJunkButton.Icon then
		MerchantSellAllJunkButton.Icon:SetDesaturated(not shouldEnable)
	end
end

local function SellBaganatorMarkedJunk()
	if not MerchantFrame or not MerchantFrame:IsVisible() then
		return
	end
	if not C_AddOns.IsAddOnLoaded("Baganator") then
		return
	end
	local junkIDs = CollectBaganatorJunkItemIDs()
	if not next(junkIDs) then
		return
	end

	local function SellInBag(bag)
		local slots = C_Container.GetContainerNumSlots(bag)
		for slot = 1, slots do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID and junkIDs[itemID] then
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and not info.isLocked and not info.hasNoValue then
					C_Container.UseContainerItem(bag, slot)
				end
			end
		end
	end

	for bag = 0, NUM_BAG_SLOTS do
		SellInBag(bag)
	end
	if C_Container.GetContainerNumSlots(5) and C_Container.GetContainerNumSlots(5) > 0 then
		SellInBag(5)
	end

	C_Timer.After(0.1, UpdateSellJunkButton)
end

-- Run after Blizzard's own update
if MerchantFrame_Update then
	hooksecurefunc("MerchantFrame_Update", UpdateSellJunkButton)
end

-- Hook the Blizzard API that the merchant button calls
if C_MerchantFrame and C_MerchantFrame.SellAllJunkItems then
	hooksecurefunc(C_MerchantFrame, "SellAllJunkItems", function()
		C_Timer.After(0.15, SellBaganatorMarkedJunk)
	end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("MERCHANT_SHOW")
f:RegisterEvent("MERCHANT_UPDATE")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:SetScript("OnEvent", function(_, event)
	if event == "MERCHANT_SHOW" then
		C_Timer.After(0, UpdateSellJunkButton)
	elseif event == "BAG_UPDATE_DELAYED" then
		if MerchantFrame and MerchantFrame:IsShown() then
			UpdateSellJunkButton()
		end
	else
		UpdateSellJunkButton()
	end
end)
