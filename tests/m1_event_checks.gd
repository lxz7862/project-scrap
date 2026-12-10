extends RefCounted

static func run(tree: SceneTree, game: Node, check: Callable) -> void:
	for scenario: String in ["trade", "clear", "timeout"]:
		var kind: String = "SMUGGLER" if scenario == "trade" else "TRIAL"
		var seed_id: int = -1
		var zone: int = -1
		for candidate: int in range(100, 150):
			var m: ScrapMission = ScrapProcedural.generate("SEC-01", 1, candidate)
			for i: int in m.sectors.size():
				if m.sectors[i]["kind"] == kind:
					zone = i
					seed_id = candidate
					break
			if zone >= 0:
				break
		check.call(zone >= 0, kind + " exists among seeded branches")
		if zone < 0:
			return
		game.launch_procedural("SEC-01", 1, {}, 1.0, seed_id)
		var arena: ScrapBattle = game.battle
		arena.set_physics_process(false)
		arena.player.set_physics_process(false)
		var room: Dictionary = arena.mission.sectors[zone]
		arena.player.position = room["event_at"]
		arena.step_encounter(0.0)
		var count: int = arena.drops.size()
		if kind == "SMUGGLER":
			arena.vault_scrap = 0
			arena.scrap_earned = 29
			check.call(arena.try_terminal_interaction() and count == arena.drops.size(), "unaffordable deal issues no crate")
			game.profile.scrap = 60
			arena.vault_scrap = 60
			arena.scrap_earned = 10
			arena.player.hp = 1
			for purchase: int in range(2):
				check.call(arena.try_terminal_interaction(), "accept smuggler deal")
				check.call(arena.drops.size() == count + purchase + 1, "one crate per purchase")
				var crate: Dictionary = arena.drops.back()["item"]
				check.call(crate["tier"] == 2 and crate["affixes"].size() == 1, "affixed Mk.II crate")
			check.call(game.profile.scrap == 10 and arena.scrap_earned == 0 and arena.player.hp == 91,
				"two trades use run scrap first, charge vault immediately and patch 45 HP each")
			check.call(not arena.try_terminal_interaction() and arena.drops.size() == count + 2, "sold-out terminal releases interaction for loot")
		else:
			var expire: bool = scenario == "timeout"
			check.call(arena.live.is_empty() and not arena.locked_gate(), "trial entry is optional")
			check.call(arena.try_terminal_interaction() and arena.locked_gate(), "trial console seals arena")
			check.call(not arena.live.is_empty() and arena.live[0].is_elite, "trial begins with an elite")
			if expire:
				arena.step_encounter(25.01)
				check.call(arena.live.is_empty() and count == arena.drops.size(), "timeout recalls foes and keeps cache sealed")
			else:
				for wave: int in range(2):
					check.call(not arena.live.is_empty(), "trial wave %d" % (wave + 1))
					for foe: ScrapHostile in arena.live.duplicate():
						foe.damage(99999, 0, foe.position.x, true)
					count = arena.drops.size()
					arena.step_encounter(1.0)
				check.call(arena.drops.size() == count + 1, "trial clears with one bonus crate")
				var prize: Dictionary = arena.drops.back()["item"]
				check.call(prize["tier"] in [2, 3] and prize["affixes"].size() == 2, "rare double-affix trial prize")
			check.call(not arena.locked_gate() and not arena.try_terminal_interaction(), "trial ends with open exits and spent console")
		game.abort()
		await tree.process_frame
