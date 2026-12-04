extends RefCounted
## Seeded randomness. Every random choice comes from a generator made here, from the world's seed
## and a name saying what it's for ("place:3/layout", "journey:1/scenery"), so the same seed
## always gives the same world, and adding a new use of randomness doesn't shift the others.


## A stable 32-bit seed for a world seed and a name (FNV-1a over both): the same on every
## platform and Godot version, unlike String.hash().
static func seed_for(world_seed: int, name: String) -> int:
	var h := 2166136261
	for byte in ("%d:%s" % [world_seed, name]).to_utf8_buffer():
		h = ((h ^ byte) * 16777619) & 0xFFFFFFFF
	return h


## A generator for one purpose in one world.
static func make(world_seed: int, name: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(world_seed, name)
	return rng
