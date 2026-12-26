local _, BUI = ...

BUI.PortalData = {
	-- newest on top, gateSpellID tells us if it's live yet
	seasons = {
		{
			name = 'Season 2',
			gateSpellID = 1286812,
			dungeons = {
				'Altar of Fangs',
				'Murder Row',
				'Den of Nalorakk',
				'The Blinding Vale',
				'Voidscar Arena',
				"Kings' Rest",
				'Temple of Sethraliss',
				'Ruby Life Pools',
			},
		},
		{
			name = 'Season 1',
			dungeons = {
				"Magisters' Terrace",
				'Maisara Caverns',
				'Nexus-Point Xenas',
				'Windrunner Spire',
				"Algeth'ar Academy",
				'Pit of Saron',
				'Seat of the Triumvirate',
				'Skyreach',
			},
		},
	},

	-- loading screens by Mythic+ ID, top and bottom cut off the black bars
	paintings = {
		[588] = { file = 7956025, top = 0.165, bottom = 0.835 }, -- fangs
		[587] = { file = 7266209, top = 0.165, bottom = 0.835 }, -- murder row
		[586] = { file = 7266210, top = 0.165, bottom = 0.835 }, -- nalorakk
		[584] = { file = 7354407, top = 0.165, bottom = 0.835 }, -- blinding vale
		[585] = { file = 7439364, top = 0.165, bottom = 0.835 }, -- voidscar
		[249] = { file = 2000399, top = 0.3, bottom = 0.84 }, -- kings rest
		[250] = { file = 2061464, top = 0.3, bottom = 0.84 }, -- sethraliss
		[399] = { file = 4550300, top = 0.165, bottom = 0.835 }, -- ruby life
	},

	-- same thing, raids by instance ID
	raidPaintings = {
		[3095] = { file = 8269724, top = 0.165, bottom = 0.835 }, -- kith'ix
		[3004] = { file = 8039537, top = 0.165, bottom = 0.835 }, -- venomous abyss
		[2987] = { file = 8122708, top = 0.165, bottom = 0.835 }, -- tidebound grotto
		[1592] = { file = 7864815, top = 0.165, bottom = 0.835 }, -- sporefall
		[2939] = { file = 7551422, top = 0.165, bottom = 0.835 }, -- dreamrift
		[2913] = { file = 7454099, top = 0.165, bottom = 0.835 }, -- quel'danas
		[2912] = { file = 7488403, top = 0.165, bottom = 0.835 }, -- voidspire
	},

	-- keys = Mythic+ IDs, names don't work outside English
	expansions = {
		{
			name = 'Midnight',
			entries = {
				{ name = 'Windrunner Spire', short = 'WS', keys = { 557 }, spellID = 1254400 },
				{ name = 'Maisara Caverns', short = 'MC', keys = { 560 }, spellID = 1254559 },
				{ name = "Magisters' Terrace", short = 'MT', keys = { 558 }, spellID = 1254572 },
				{ name = 'Nexus-Point Xenas', short = 'NPX', keys = { 559 }, spellID = 1254563 },
				{ name = 'Murder Row', short = 'MR', keys = { 587 }, spellID = 1286809 },
				{ name = 'Den of Nalorakk', short = 'DON', keys = { 586 }, spellID = 1286807 },
				{ name = 'The Blinding Vale', short = 'BV', keys = { 584 }, spellID = 1286801 },
				{ name = 'Voidscar Arena', short = 'VSA', keys = { 585 }, spellID = 1286804 },
				{ name = 'Altar of Fangs', short = 'AOF', keys = { 588 }, spellID = 1286812 },
			},
		},
		{
			name = 'War Within',
			entries = {
				{ name = 'City of Threads', keys = { 502 }, spellID = 445416 },
				{ name = 'Ara-Kara, City of Echoes', keys = { 503 }, spellID = 445417 },
				{ name = 'Stonevault', keys = { 501 }, spellID = 445269 },
				{ name = 'Dawnbreaker', keys = { 505 }, spellID = 445414 },
				{ name = 'The Rookery', keys = { 500 }, spellID = 445443 },
				{ name = 'Darkflame Cleft', keys = { 504 }, spellID = 445441 },
				{ name = 'Cinderbrew Meadery', keys = { 506 }, spellID = 445440 },
				{ name = 'Priory of the Sacred Flame', keys = { 499 }, spellID = 445444 },
				{ name = 'Operation: Floodgate', keys = { 525 }, spellID = 1216786 },
				{ name = "Eco-Dome Al'dani", keys = { 542 }, spellID = 1237215 },
			},
		},
		{
			name = 'Dragonflight',
			entries = {
				{ name = 'Ruby Life Pools', short = 'RLP', keys = { 399 }, spellID = 393256 },
				{ name = 'Nokhud Offensive', keys = { 400 }, spellID = 393262 },
				{ name = 'Azure Vault', keys = { 401 }, spellID = 393279 },
				{ name = "Algeth'ar Academy", short = 'AA', keys = { 402 }, spellID = 393273 },
				{ name = 'Uldaman', keys = { 403 }, spellID = 393222 },
				{ name = 'Neltharus', keys = { 404 }, spellID = 393276 },
				{ name = 'Brackenhide Hollow', keys = { 405 }, spellID = 393267 },
				{ name = 'Halls of Infusion', keys = { 406 }, spellID = 393283 },
				{ name = 'Dawn of the Infinite', keys = { 463, 464 }, spellID = 424197 },
			},
		},
		{
			name = 'Shadowlands',
			entries = {
				{ name = 'The Necrotic Wake', keys = { 376 }, spellID = 354462 },
				{ name = 'Plaguefall', keys = { 379 }, spellID = 354463 },
				{ name = 'Mists of Tirna Scithe', keys = { 375 }, spellID = 354464 },
				{ name = 'Halls of Atonement', keys = { 378 }, spellID = 354465 },
				{ name = 'Spires of Ascension', keys = { 381 }, spellID = 354466 },
				{ name = 'Theater of Pain', keys = { 382 }, spellID = 354467 },
				{ name = 'De Other Side', keys = { 377 }, spellID = 354468 },
				{ name = 'Sanguine Depths', keys = { 380 }, spellID = 354469 },
				{ name = 'Tazavesh, the Veiled Market', keys = { 391, 392 }, spellID = 367416 },
			},
		},
		{
			name = 'Battle for Azeroth',
			entries = {
				{ name = "Atal'Dazar", keys = { 244 }, spellID = 424187 },
				{ name = 'Freehold', keys = { 245 }, spellID = 410071 },
				{ name = 'Waycrest Manor', keys = { 248 }, spellID = 424167 },
				{ name = 'The Underrot', keys = { 251 }, spellID = 410074 },
				{ name = 'Mechagon', keys = { 369, 370 }, spellID = 373274 },
				{ name = 'Siege of Boralus', keys = { 353 }, spellIDAlliance = 445418, spellIDHorde = 464256 },
				{ name = 'The MOTHERLODE!!', keys = { 247 }, spellIDAlliance = 467553, spellIDHorde = 467555 },
				{ name = "Kings' Rest", short = 'KR', keys = { 249 }, spellID = 1286831 },
				{ name = 'Temple of Sethraliss', short = 'TOS', keys = { 250 }, spellID = 1286828 },
			},
		},
		{
			name = 'Legion',
			entries = {
				{ name = 'Darkheart Thicket', keys = { 198 }, spellID = 424163 },
				{ name = 'Black Rook Hold', keys = { 199 }, spellID = 424153 },
				{ name = 'Halls of Valor', keys = { 200 }, spellID = 393764 },
				{ name = "Neltharion's Lair", keys = { 206 }, spellID = 410078 },
				{ name = 'Court of Stars', keys = { 210 }, spellID = 393766 },
				{ name = 'Karazhan', keys = { 227, 234 }, spellID = 373262 },
				-- yes two spells, same place, new one first
				{ name = 'Seat of the Triumvirate', short = 'SEAT', keys = { 239, 583 }, spellIDs = { 1254551, 252631 } },
			},
		},
		{
			name = 'Warlords of Draenor',
			entries = {
				{ name = 'Everbloom', keys = { 168 }, spellID = 159901 },
				{ name = 'Bloodmaul Slag Mines', keys = { 163 }, spellID = 159895 },
				{ name = 'Auchindoun', keys = { 164 }, spellID = 159897 },
				{ name = 'Skyreach', short = 'SR', keys = { 161 }, spellID = 159898 },
				{ name = 'Upper Blackrock Spire', keys = { 167 }, spellID = 159902 },
				{ name = 'Grimrail Depot', keys = { 166 }, spellID = 159900 },
				{ name = 'Iron Docks', keys = { 169 }, spellID = 159896 },
				{ name = 'Shadowmoon Burial Grounds', keys = { 165 }, spellID = 159899 },
			},
		},
		{
			name = 'Mists of Pandaria',
			entries = {
				{ name = 'Siege of Niuzao', keys = { 59 }, spellID = 131228 },
				{ name = 'Scholomance', keys = { 76 }, spellID = 131232 },
				{ name = 'Scarlet Monastery', keys = { 78 }, spellID = 131229 },
				{ name = 'Scarlet Halls', keys = { 77 }, spellID = 131231 },
				{ name = 'Gate of the Setting Sun', keys = { 57 }, spellID = 131225 },
				{ name = "Mogu'Shan Palace", keys = { 60 }, spellID = 131222 },
				{ name = 'Shado-Pan Monastery', keys = { 58 }, spellID = 131206 },
				{ name = 'Stormstout Brewery', keys = { 56 }, spellID = 131205 },
				{ name = 'Temple of the Jade Serpent', keys = { 2 }, spellID = 131204 },
			},
		},
		{
			name = 'Cataclysm',
			entries = {
				{ name = 'Vortex Pinnacle', keys = { 438 }, spellID = 410080 },
				{ name = 'Throne of the Tides', keys = { 456 }, spellID = 424142 },
				{ name = 'Grim Batol', keys = { 507 }, spellID = 445424 },
			},
		},
		{
			name = 'Wrath of the Lich King',
			entries = {
				{ name = 'Pit of Saron', short = 'POS', keys = { 556 }, spellID = 1254555 },
			},
		},
		{
			name = 'Raids',
			entries = {
				{ name = 'Liberation of Undermine', spellID = 1226482 },
				{ name = 'Manaforge Omega', spellID = 1239155 },
				{ name = 'Vault of the Incarnates', spellID = 432254 },
				{ name = 'Aberrus, the Shadowed Crucible', spellID = 432257 },
				{ name = "Amirdrassil, the Dream's Hope", spellID = 432258 },
				{ name = 'Castle Nathria', spellID = 373190 },
				{ name = 'Sanctum of Domination', spellID = 373191 },
				{ name = 'Sepulcher of the First Ones', spellID = 373192 },
			},
		},
	},
}
