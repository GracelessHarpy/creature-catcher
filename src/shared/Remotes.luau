--!strict
-- One place for every RemoteEvent / RemoteFunction name.
-- The server creates them; the client waits for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	Events = { "State", "Notify", "CatchResult" },
	Functions = { "Request" },
}

local Remotes = {}

local function getFolder(): Folder
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			for _, name in NAMES.Events do
				local e = Instance.new("RemoteEvent")
				e.Name = name
				e.Parent = folder
			end
			for _, name in NAMES.Functions do
				local f = Instance.new("RemoteFunction")
				f.Name = name
				f.Parent = folder
			end
			folder.Parent = ReplicatedStorage
		end
		return folder :: Folder
	end
	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.Event(name: string): RemoteEvent
	return getFolder():WaitForChild(name) :: RemoteEvent
end

function Remotes.Function(name: string): RemoteFunction
	return getFolder():WaitForChild(name) :: RemoteFunction
end

return Remotes
