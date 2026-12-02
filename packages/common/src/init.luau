--!strict
-- Common: small, dependency-free helpers shared by every game in this repo.
-- Mounted in each game at ReplicatedStorage.Common (see games/*/default.project.json).

return {
	Format = require(script.Format),
	Weighted = require(script.Weighted),
}
