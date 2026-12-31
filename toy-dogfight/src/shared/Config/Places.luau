--!strict
-- Which places of the experience do what (docs/OPS.md 2). 0 = not set up yet: then one server does both, whoever picks first decides.
-- With ids: missions run in `Ops` (Max Players 3, Roblox fills squads by itself), Battle in `Battle` (12).
-- workspace attribute `StartMode` = "Battle" (Studio, tests): the server is a Battle server from the start and stays one.
return {
	Ops = 0,
	Battle = 0,
}
