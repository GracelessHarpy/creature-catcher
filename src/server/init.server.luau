--!strict
-- Server entry point. Builds the world, then starts every service in order.

local Services = script:WaitForChild("Services")

local WorldBuilder = require(Services.WorldBuilder)
local DataService = require(Services.DataService)
local WildService = require(Services.WildService)
local GameService = require(Services.GameService)

WorldBuilder.Build()
DataService.Init()
DataService.Start()
WildService.Start()
GameService.Start()

print("[CreatureCatcher] Server started")
