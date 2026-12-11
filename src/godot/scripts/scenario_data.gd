extends RefCounted
class_name ScenarioData

const MATCH_SETTINGS: Dictionary = {
	"situation_count": 8,
	"decision_time_seconds": 3.0,
	"one_star_accuracy": 0.20,
	"two_star_accuracy": 0.45,
	"three_star_accuracy": 0.70,
	"hint_after_errors": 2,
	"good_radius": {5: 15.0, 8: 13.0, 11: 11.0},
	"close_radius": {5: 25.0, 8: 22.0, 11: 19.0},
	"level2_time_start": 4.0,
	"level2_time_end": 3.0,
	"level3_time_start": 4.0,
	"level3_time_end": 2.8,
	"ring_count": 3,
	"live_phase_count": 30,
	"live_time_start": 2.5,
	"live_time_end": 1.9,
	"live_half_time_seconds": 1.4,
	"live_feedback_seconds": 0.7,
	"live_player_speed": 32.0,
	"theme_situation_count": 6,
	"theme_time_start": 4.6,
	"theme_time_end": 3.4,
	# A team mate presses the ball when it is this close (field units)...
	"presser_reach": 42.0,
	# ...but never stands closer than this to the good spot.
	"presser_clearance": 14.0,
	# Minimum distance between two players' feet, in field units (≈ 2 world
	# units, a shoulder width at match scale): bodies never overlap.
	"min_player_gap": 4.0,
	# The player carrying the ball stands this far behind it (field units), so
	# the ball sits at their feet; a player already this close to the ball and
	# placed on purpose by the situation is the carrier where they stand.
	"carrier_behind": 1.5,
	"carrier_reach": 3.0,
	# Live match: the carrier walks the ball forward this far during a phase.
	"carrier_advance": 4.0
}

static func stars_for_accuracy(accuracy: float) -> int:
	if accuracy >= float(MATCH_SETTINGS["three_star_accuracy"]):
		return 3
	if accuracy >= float(MATCH_SETTINGS["two_star_accuracy"]):
		return 2
	if accuracy >= float(MATCH_SETTINGS["one_star_accuracy"]):
		return 1
	return 0

const POSITION_SETS: Dictionary = {
	5: [
		{"id": "gk", "role": "GK", "fr": "Gardien", "nl": "Doelman", "x": 50.0, "y": 133.0},
		{"id": "cb", "role": "CB", "fr": "Défenseur", "nl": "Verdediger", "x": 50.0, "y": 106.0},
		{"id": "lw", "role": "W", "fr": "Ailier gauche", "nl": "Linkerflank", "x": 14.0, "y": 80.0},
		{"id": "rw", "role": "W", "fr": "Ailier droit", "nl": "Rechterflank", "x": 86.0, "y": 80.0},
		{"id": "st", "role": "ST", "fr": "Attaquant", "nl": "Spits", "x": 50.0, "y": 50.0}
	],
	8: [
		{"id": "gk", "role": "GK", "fr": "Gardien", "nl": "Doelman", "x": 50.0, "y": 133.0},
		{"id": "lb", "role": "FB", "fr": "Arrière gauche", "nl": "Linksachter", "x": 18.0, "y": 108.0},
		{"id": "cb", "role": "CB", "fr": "Défenseur central", "nl": "Centrale verdediger", "x": 50.0, "y": 113.0},
		{"id": "rb", "role": "FB", "fr": "Arrière droit", "nl": "Rechtsachter", "x": 82.0, "y": 108.0},
		{"id": "lm", "role": "W", "fr": "Milieu gauche", "nl": "Linkermiddenvelder", "x": 16.0, "y": 76.0},
		{"id": "cm", "role": "CM", "fr": "Milieu central", "nl": "Centrale middenvelder", "x": 50.0, "y": 84.0},
		{"id": "rm", "role": "W", "fr": "Milieu droit", "nl": "Rechtermiddenvelder", "x": 84.0, "y": 76.0},
		{"id": "st", "role": "ST", "fr": "Attaquant", "nl": "Spits", "x": 50.0, "y": 50.0}
	],
	11: [
		{"id": "gk", "role": "GK", "fr": "Gardien", "nl": "Doelman", "x": 50.0, "y": 133.0},
		{"id": "lb", "role": "FB", "fr": "Arrière gauche", "nl": "Linksachter", "x": 13.0, "y": 108.0},
		{"id": "lcb", "role": "CB", "fr": "Défenseur central gauche", "nl": "Linker centrale verdediger", "x": 36.0, "y": 115.0},
		{"id": "rcb", "role": "CB", "fr": "Défenseur central droit", "nl": "Rechter centrale verdediger", "x": 64.0, "y": 115.0},
		{"id": "rb", "role": "FB", "fr": "Arrière droit", "nl": "Rechtsachter", "x": 87.0, "y": 108.0},
		{"id": "dm", "role": "CM", "fr": "Milieu défensif", "nl": "Verdedigende middenvelder", "x": 50.0, "y": 94.0},
		{"id": "lcm", "role": "CM", "fr": "Milieu gauche", "nl": "Linkse middenvelder", "x": 30.0, "y": 75.0},
		{"id": "rcm", "role": "CM", "fr": "Milieu droit", "nl": "Rechtse middenvelder", "x": 70.0, "y": 75.0},
		{"id": "lw", "role": "W", "fr": "Ailier gauche", "nl": "Linksbuiten", "x": 12.0, "y": 48.0},
		{"id": "st", "role": "ST", "fr": "Attaquant", "nl": "Spits", "x": 50.0, "y": 40.0},
		{"id": "rw", "role": "W", "fr": "Ailier droit", "nl": "Rechtsbuiten", "x": 88.0, "y": 48.0}
	]
}

const TACTICAL_SCENARIOS: Array[Dictionary] = [
	{"id": "gk_open_1", "role": "GK", "state": "open", "ball": [30.0, 112.0], "target": [46.0, 121.0], "decoys": [[50.0, 136.0], [28.0, 92.0]], "tip": {"fr": "Sors de ton but : ton équipier peut te redonner le ballon.", "nl": "Kom uit je doel: je ploegmaat kan de bal naar jou terugspelen."}},
	{"id": "gk_open_2", "role": "GK", "state": "open", "ball": [50.0, 72.0], "target": [50.0, 106.0], "decoys": [[50.0, 136.0], [50.0, 78.0]], "tip": {"fr": "Le ballon est loin : avance pour aider ton équipe.", "nl": "De bal is ver weg: kom naar voren om je ploeg te helpen."}},
	{"id": "gk_close_1", "role": "GK", "state": "close", "ball": [50.0, 98.0], "target": [50.0, 121.0], "decoys": [[50.0, 137.0], [28.0, 124.0]], "tip": {"fr": "Avance face au ballon : ton but paraîtra plus petit.", "nl": "Kom voor de bal: zo lijkt je doel kleiner."}},
	{"id": "gk_close_2", "role": "GK", "state": "close", "ball": [16.0, 112.0], "target": [39.0, 131.0], "decoys": [[64.0, 131.0], [50.0, 108.0]], "tip": {"fr": "Le ballon est sur le côté : protège le premier poteau.", "nl": "De bal is aan de zijkant: bescherm de eerste paal."}},
	{"id": "cb_open_1", "role": "CB", "state": "open", "ball": [50.0, 133.0], "target": [20.0, 118.0], "decoys": [[50.0, 119.0], [36.0, 84.0]], "tip": {"fr": "Le gardien a le ballon : écarte-toi près de la surface.", "nl": "De keeper heeft de bal: ga breed naast het strafschopgebied."}},
	{"id": "cb_open_2", "role": "CB", "state": "open", "ball": [56.0, 70.0], "target": [38.0, 92.0], "decoys": [[38.0, 124.0], [44.0, 50.0]], "tip": {"fr": "Monte avec l’équipe, mais reste derrière le ballon.", "nl": "Schuif mee op, maar blijf achter de bal."}},
	{"id": "cb_close_1", "role": "CB", "state": "close", "ball": [50.0, 88.0], "target": [42.0, 112.0], "decoys": [[50.0, 78.0], [12.0, 110.0]], "tip": {"fr": "Reste entre le ballon et notre but.", "nl": "Blijf tussen de bal en ons doel."}},
	{"id": "cb_close_2", "role": "CB", "state": "close", "ball": [15.0, 94.0], "target": [29.0, 114.0], "decoys": [[15.0, 80.0], [78.0, 114.0]], "tip": {"fr": "Glisse vers le ballon et protège le but.", "nl": "Schuif naar de bal en bescherm het doel."}},
	{"id": "fb_open_1", "role": "FB", "state": "open", "ball": [50.0, 133.0], "target": [8.0, 104.0], "decoys": [[40.0, 122.0], [10.0, 58.0]], "tip": {"fr": "Le gardien a le ballon : écarte-toi jusqu’à la ligne de touche.", "nl": "De keeper heeft de bal: ga breed tot aan de zijlijn."}},
	{"id": "fb_open_2", "role": "FB", "state": "open", "ball": [50.0, 112.0], "target": [8.0, 90.0], "decoys": [[38.0, 114.0], [45.0, 84.0]], "tip": {"fr": "Monte et écarte-toi : la passe sera plus sûre.", "nl": "Ga hoog en breed staan: de pass wordt zo veiliger."}},
	{"id": "fb_close_1", "role": "FB", "state": "close", "ball": [15.0, 84.0], "target": [18.0, 108.0], "decoys": [[15.0, 70.0], [52.0, 110.0]], "tip": {"fr": "Le ballon est de ton côté : place-toi entre lui et notre but.", "nl": "De bal is aan jouw kant: ga tussen de bal en ons doel staan."}},
	{"id": "fb_close_2", "role": "FB", "state": "close", "ball": [85.0, 90.0], "target": [32.0, 112.0], "decoys": [[8.0, 100.0], [76.0, 84.0]], "tip": {"fr": "Le ballon est de l’autre côté : glisse vers le milieu.", "nl": "De bal is aan de overkant: schuif naar het midden."}},
	{"id": "cm_open_1", "role": "CM", "state": "open", "ball": [40.0, 112.0], "target": [58.0, 90.0], "decoys": [[42.0, 104.0], [44.0, 48.0]], "tip": {"fr": "Démarque-toi entre les adversaires et montre-toi.", "nl": "Kom vrij tussen de tegenstanders en toon je."}},
	{"id": "cm_open_2", "role": "CM", "state": "open", "ball": [12.0, 70.0], "target": [34.0, 76.0], "decoys": [[12.0, 82.0], [82.0, 70.0]], "tip": {"fr": "Aide ton équipier : place-toi près de lui sans prendre sa place.", "nl": "Help je ploegmaat: kom dichtbij, maar ga niet op zijn plek staan."}},
	{"id": "cm_close_1", "role": "CM", "state": "close", "ball": [50.0, 68.0], "target": [48.0, 92.0], "decoys": [[48.0, 52.0], [10.0, 90.0]], "tip": {"fr": "Place-toi devant nos défenseurs et ferme le milieu.", "nl": "Ga voor onze verdedigers staan en sluit het midden."}},
	{"id": "cm_close_2", "role": "CM", "state": "close", "ball": [15.0, 74.0], "target": [36.0, 90.0], "decoys": [[82.0, 86.0], [15.0, 60.0]], "tip": {"fr": "Glisse vers le côté du ballon.", "nl": "Schuif mee naar de kant van de bal."}},
	{"id": "w_open_1", "role": "W", "state": "open", "ball": [46.0, 110.0], "target": [8.0, 74.0], "decoys": [[38.0, 98.0], [46.0, 60.0]], "tip": {"fr": "Écarte-toi presque jusqu’à la ligne de touche.", "nl": "Ga breed staan, bijna tot aan de zijlijn."}},
	{"id": "w_open_2", "role": "W", "state": "open", "ball": [50.0, 75.0], "target": [10.0, 44.0], "decoys": [[40.0, 68.0], [10.0, 98.0]], "tip": {"fr": "Monte et écarte-toi : prépare-toi à recevoir le ballon.", "nl": "Ga hoog en breed staan. Maak je klaar voor de bal."}},
	{"id": "w_close_1", "role": "W", "state": "close", "ball": [15.0, 74.0], "target": [20.0, 98.0], "decoys": [[15.0, 58.0], [50.0, 38.0]], "tip": {"fr": "Reviens et aide ton équipe de ton côté.", "nl": "Kom terug en help je ploeg aan jouw kant."}},
	{"id": "w_close_2", "role": "W", "state": "close", "ball": [85.0, 80.0], "target": [32.0, 94.0], "decoys": [[8.0, 66.0], [80.0, 70.0]], "tip": {"fr": "Le ballon est de l’autre côté : rentre vers le milieu.", "nl": "De bal is aan de overkant: schuif naar binnen."}},
	{"id": "st_open_1", "role": "ST", "state": "open", "ball": [50.0, 112.0], "target": [50.0, 54.0], "decoys": [[50.0, 94.0], [14.0, 100.0]], "tip": {"fr": "Reste haut : tu rends le terrain long.", "nl": "Blijf hoog: zo maak jij het veld lang."}},
	{"id": "st_open_2", "role": "ST", "state": "open", "ball": [12.0, 60.0], "target": [45.0, 32.0], "decoys": [[12.0, 48.0], [45.0, 92.0]], "tip": {"fr": "Va devant le but et prépare-toi à recevoir le centre.", "nl": "Loop voor het doel en maak je klaar voor de voorzet."}},
	{"id": "st_close_1", "role": "ST", "state": "close", "ball": [40.0, 30.0], "target": [42.0, 46.0], "decoys": [[40.0, 16.0], [42.0, 92.0]], "tip": {"fr": "Tu es le premier défenseur : mets la pression.", "nl": "Jij bent de eerste verdediger: zet druk."}},
	{"id": "st_close_2", "role": "ST", "state": "close", "ball": [50.0, 8.0], "target": [50.0, 36.0], "decoys": [[50.0, 18.0], [50.0, 84.0]], "tip": {"fr": "Ferme la passe vers le milieu.", "nl": "Sluit de pass naar het midden af."}}
]

## Thematic moments transcribed from the existing game's tagged football situations.
static func thematic_scenarios_for(team_size: int, position_id: String, theme_id: String) -> Array[Dictionary]:
	var role := String(position_for(team_size, position_id).get("role", "CM"))
	var all: Array[Dictionary] = [
		_theme("p_st_1", "press2", "ST", "close", [16,36], [29,33], [17,45], [50,76], "Ton équipier presse. Ferme la passe vers l’intérieur.", "Je ploegmaat zet druk. Sluit de pass naar binnen."),
		_theme("p_st_2", "press2", "ST", "close", [30,22], [44,24], [24,8], [50,70], "Ton équipier presse. Ferme la passe vers l’autre défenseur.", "Je ploegmaat zet druk. Sluit de pass naar de andere verdediger."),
		_theme("p_w_1", "press2", "W", "close", [14,58], [24,51], [15,67], [14,24], "Ton équipier presse par derrière. Viens fermer devant lui.", "Je ploegmaat zet druk van achter. Kom voor hem de ruimte sluiten."),
		_theme("p_w_2", "press2", "W", "close", [20,70], [26,62], [21,79], [14,30], "Viens aider et ferme la passe en retrait.", "Kom helpen en sluit de pass naar achteren."),
		_theme("p_cb_1", "press2", "CB", "close", [16,82], [27,96], [12,70], [70,108], "Ton équipier presse. Couvre derrière lui, côté intérieur.", "Je ploegmaat zet druk. Dek achter hem aan de binnenkant."),
		_theme("p_cb_2", "press2", "CB", "close", [30,70], [38,86], [26,58], [30,122], "Reste en diagonale derrière lui pour protéger le but.", "Blijf schuin achter hem om het doel te beschermen."),
		_theme("p_fb_1", "press2", "FB", "close", [16,62], [22,76], [12,46], [40,110], "Couvre derrière ton équipier s’il se fait dépasser.", "Dek achter je ploegmaat als hij voorbijgelopen wordt."),
		_theme("p_cm_1", "press2", "CM", "close", [22,54], [33,51], [23,63], [50,96], "Ton équipier presse. Ferme la passe vers le milieu.", "Je ploegmaat zet druk. Sluit de pass naar het midden."),
		_theme("o_w_1", "one2", "W", "open", [28,60], [14,44], [24,62], [14,76], "Passe et file dans le dos du défenseur.", "Speel de bal en loop achter de verdediger."),
		_theme("o_w_2", "one2", "W", "open", [34,40], [18,26], [30,42], [12,64], "Passe puis pars dans l’espace pour recevoir le ballon.", "Speel en loop de ruimte in om de bal terug te krijgen."),
		_theme("o_st_1", "one2", "ST", "open", [20,46], [38,24], [26,44], [50,64], "Tu as donné le ballon. File maintenant derrière le défenseur.", "Je speelde de bal af. Loop nu achter de verdediger."),
		_theme("o_st_2", "one2", "ST", "open", [60,44], [46,22], [56,40], [50,62], "Passe ton adversaire et cours vers le but.", "Speel je tegenstander voorbij en loop naar het doel."),
		_theme("o_fb_1", "one2", "FB", "open", [22,70], [8,54], [24,76], [14,100], "Déborde le long de la ligne pour recevoir la passe.", "Loop buitenom langs de zijlijn om de bal te ontvangen."),
		_theme("o_fb_2", "one2", "FB", "open", [30,84], [12,70], [26,86], [12,104], "Fais la passe et monte le long de la ligne.", "Speel de bal en loop langs de zijlijn naar voren."),
		_theme("o_cm_1", "one2", "CM", "open", [40,58], [30,40], [36,60], [40,86], "Cours après ta passe : ton équipier te la remet.", "Loop na je pass. Je ploegmaat speelt de bal terug."),
		_theme("o_cm_2", "one2", "CM", "open", [24,64], [38,48], [28,66], [40,90], "File dans l’espace derrière le défenseur.", "Loop in de ruimte achter de verdediger."),
		_theme("b_w_1", "back", "W", "close", [44,62], [32,84], [14,40], [44,52], "Ballon perdu ! Reviens entre le ballon et ton but.", "Balverlies! Kom terug tussen de bal en je doel."),
		_theme("b_w_2", "back", "W", "close", [26,48], [20,72], [12,34], [26,40], "Le contre arrive de ton côté. Reviens vite !", "De tegenaanval komt aan jouw kant. Kom snel terug!"),
		_theme("b_st_1", "back", "ST", "close", [42,62], [46,74], [40,32], [42,52], "Ballon perdu ! Reviens devant le ballon pour gêner l’adversaire.", "Balverlies! Kom terug voor de bal en hinder de tegenstander."),
		_theme("b_st_2", "back", "ST", "close", [70,54], [58,68], [60,28], [72,44], "Reviens à l’intérieur, entre le ballon et ton but.", "Kom centraal terug tussen de bal en je doel."),
		_theme("b_cb_1", "back", "CB", "close", [36,58], [42,100], [36,66], [14,104], "Ne plonge pas. Recule et protège le but.", "Duik er niet in. Zak terug en bescherm het doel."),
		_theme("b_cb_2", "back", "CB", "close", [62,50], [48,96], [62,58], [50,54], "Ils arrivent vite. Recule d’abord, puis défends.", "Ze komen snel. Zak eerst terug en verdedig dan."),
		_theme("b_gk_1", "back", "GK", "close", [40,64], [46,113], [50,137], [42,88], "Avance vers ta surface pour intercepter les longs ballons.", "Kom uit je doel om lange ballen te onderscheppen."),
		_theme("b_gk_2", "back", "GK", "close", [30,80], [44,118], [50,137], [34,96], "L’attaquant arrive. Sors un peu du but, du côté du ballon.", "De aanvaller komt eraan. Kom uit je doel aan de kant van de bal."),
		_theme("b_fb_1", "back", "FB", "close", [40,64], [30,100], [12,56], [40,72], "Ballon perdu ! Reviens à l’intérieur pour protéger ton but.", "Balverlies! Kom naar binnen terug om je doel te beschermen."),
		_theme("b_cm_1", "back", "CM", "close", [44,56], [46,82], [30,38], [44,48], "Sprint vers l’arrière et protège ta défense.", "Sprint terug en bescherm je verdediging."),
		_theme("s_st_1", "set", "ST", "open", [4,4], [42,10], [10,8], [50,40], "Corner ! Va au premier poteau, devant ton défenseur.", "Hoekschop! Loop voor je verdediger naar de eerste paal."),
		_theme("s_st_2", "set", "ST", "open", [3,40], [18,30], [20,60], [70,34], "Touche ! Approche-toi de la ligne et demande le ballon.", "Inworp! Kom naar de zijlijn en vraag om de bal."),
		_theme("s_st_3", "set", "ST", "close", [4,136], [44,100], [40,132], [46,50], "Sur leur corner, attends le ballon repoussé au bord de la surface.", "Bij hun hoekschop wacht je op de weggewerkte bal bij het strafschopgebied."),
		_theme("s_w_1", "set", "W", "open", [96,4], [38,14], [88,10], [24,52], "Corner de l’autre côté. Va au deuxième poteau.", "Hoekschop aan de overkant. Loop naar de tweede paal."),
		_theme("s_w_2", "set", "W", "open", [3,66], [12,52], [14,86], [60,56], "Démarque-toi le long de la ligne pour la touche.", "Maak je vrij langs de lijn bij de inworp."),
		_theme("s_w_3", "set", "W", "close", [3,62], [12,72], [11,54], [50,82], "Sur leur touche, protège ton but entre l’attaquant et la cage.", "Bij hun inworp bescherm je het doel tussen aanvaller en goal."),
		_theme("s_cb_1", "set", "CB", "open", [4,4], [46,62], [44,14], [46,118], "Sur notre corner, reste derrière pour arrêter le contre.", "Bij onze hoekschop blijf je achteraan om de counter te stoppen."),
		_theme("s_cb_2", "set", "CB", "close", [4,136], [34,125], [10,130], [50,96], "Sur leur corner, protège le premier poteau.", "Bij hun hoekschop bescherm je de eerste paal."),
		_theme("s_cb_3", "set", "CB", "open", [3,98], [16,110], [44,124], [40,70], "Propose une passe sûre derrière le ballon près de ton but.", "Bied een veilige pass achter de bal aan bij je eigen doel."),
		_theme("s_gk_1", "set", "GK", "close", [4,136], [54,131], [39,135], [50,112], "Sur leur corner, reste au centre de ton but.", "Bij hun hoekschop blijf je in het midden van je doel."),
		_theme("s_gk_2", "set", "GK", "open", [4,4], [50,100], [50,137], [50,60], "Sur notre corner, avance jusqu’au bord de ta surface.", "Bij onze hoekschop kom je tot de rand van je doelgebied."),
		_theme("s_fb_1", "set", "FB", "open", [3,88], [12,76], [6,90], [50,100], "Démarque-toi devant le lanceur pour recevoir la touche.", "Maak je vrij voor de ingooier om de bal te ontvangen."),
		_theme("s_fb_2", "set", "FB", "close", [3,80], [12,90], [11,72], [50,104], "Sur leur touche, place-toi entre ton joueur et ton but.", "Bij hun inworp ga je tussen jouw speler en je doel staan."),
		_theme("s_cm_1", "set", "CM", "open", [4,4], [50,76], [44,14], [50,118], "Reste disponible derrière l’action pour récupérer le ballon repoussé.", "Blijf aanspeelbaar achter de actie om de weggewerkte bal op te vangen.")
	]
	all.append_array(_ported_situations())
	var position := position_for(team_size, position_id)
	var selected: Array[Dictionary] = []
	for scenario: Dictionary in all:
		if String(scenario.get("theme", "")) == theme_id and String(scenario.get("role", "")) == role:
			selected.append(prepared(scenario, position))
	return selected

## Return the role-specific situations with recorded mistakes, most frequent first.
static func weak_scenarios_for(team_size: int, position_id: String, misses: Dictionary) -> Array[Dictionary]:
	var pool := tactical_scenarios_for(team_size, position_id)
	for theme_id in ["press2", "one2", "back", "set"]:
		pool.append_array(thematic_scenarios_for(team_size, position_id, theme_id))
	var selected: Array[Dictionary] = []
	for scenario: Dictionary in pool:
		var count := int(misses.get(String(scenario.get("id", "")), 0))
		if count <= 0:
			continue
		var item := scenario.duplicate(true)
		item["miss_count"] = count
		selected.append(item)
	selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("miss_count", 0)) > int(b.get("miss_count", 0))
	)
	return selected

static func _theme(id: String, theme: String, role: String, state: String, ball: Array, target: Array, decoy_a: Array, decoy_b: Array, fr: String, nl: String) -> Dictionary:
	return {"id": id, "theme": theme, "role": role, "state": state, "ball": ball, "target": target, "decoys": [decoy_a, decoy_b], "tip": {"fr": fr, "nl": nl}}

const ROLE_FEEDBACK: Dictionary = {
	"GK": {
		"open": {"fr": "Comme gardien, tu peux aussi te rendre disponible pour aider à relancer.", "nl": "Als doelman kun je aanspeelbaar zijn en helpen om de aanval te starten."},
		"close": {"fr": "Reste près de ton but, entre le ballon et le milieu de ta cage.", "nl": "Blijf dicht bij je doel, tussen de bal en het midden van je doel."}
	},
	"CB": {
		"open": {"fr": "Avance avec ton équipe et reste prêt à couvrir derrière.", "nl": "Schuif mee op met je ploeg en blijf klaar om achteraan te helpen."},
		"close": {"fr": "Protège le milieu devant ton but et ne fonce pas tous sur le ballon.", "nl": "Bescherm het midden voor je doel en storm niet allemaal op de bal af."}
	},
	"FB": {
		"open": {"fr": "Écarte-toi le long de la ligne pour offrir une solution de passe.", "nl": "Ga breed langs de zijlijn en bied een oplossing voor een pass."},
		"close": {"fr": "Reviens protéger ton côté et aide ta défense.", "nl": "Kom terug om jouw kant te beschermen en help je verdediging."}
	},
	"CM": {
		"open": {"fr": "Trouve une place libre entre la défense et l’attaque.", "nl": "Zoek een vrije plek tussen de verdediging en de aanval."},
		"close": {"fr": "Aide ton équipe au milieu et ferme les espaces vers l’avant.", "nl": "Help je ploeg op het middenveld en sluit de ruimte naar voren."}
	},
	"W": {
		"open": {"fr": "Écarte-toi pour agrandir le terrain et devenir une option de passe.", "nl": "Ga breed staan om het veld groot te maken en aanspeelbaar te zijn."},
		"close": {"fr": "Reviens aider ton équipe et ferme l’espace sur ton côté.", "nl": "Kom terug om je ploeg te helpen en sluit de ruimte aan jouw kant."}
	},
	"ST": {
		"open": {"fr": "Reste disponible devant et cherche l’espace derrière la défense.", "nl": "Blijf vooraan aanspeelbaar en zoek ruimte achter de verdediging."},
		"close": {"fr": "Tu es le premier défenseur : mets la pression sans te jeter.", "nl": "Jij bent de eerste verdediger: zet druk, maar vlieg er niet in."}
	}
}

## Return position data for the selected team format.
static func positions_for(team_size: int) -> Array:
	return POSITION_SETS.get(team_size, POSITION_SETS[5])

## Return one position by its stable identifier.
static func position_for(team_size: int, position_id: String) -> Dictionary:
	for position: Dictionary in positions_for(team_size):
		if String(position.get("id", "")) == position_id:
			return position
	return positions_for(team_size)[0]

## The same place in another format: the position with the same id, else
## the first one with the same role, else the first position.
static func remap_position(position_id: String, from_team_size: int, to_team_size: int) -> String:
	var targets := positions_for(to_team_size)
	for entry: Dictionary in targets:
		if String(entry.get("id", "")) == position_id:
			return position_id
	var role := String(position_for(from_team_size, position_id).get("role", ""))
	for entry: Dictionary in targets:
		if String(entry.get("role", "")) == role:
			return String(entry.get("id", ""))
	return String(targets[0].get("id", ""))

## Create eight balanced, shuffled opening/closing decisions.
static func create_open_close_rounds() -> Array[Dictionary]:
	var possession: Array[bool] = [true, true, true, true, false, false, false, false]
	possession.shuffle()
	var rounds: Array[Dictionary] = []
	for team_has_ball: bool in possession:
		rounds.append({"team_has_ball": team_has_ball, "state": "open" if team_has_ball else "close"})
	return rounds

## Explain the role-specific positioning idea for the current possession.
static func feedback_for(position_id: String, team_size: int, language: String, team_has_ball: bool) -> String:
	var position: Dictionary = position_for(team_size, position_id)
	var role := String(position.get("role", "CM"))
	var action := "open" if team_has_ball else "close"
	var role_tips: Dictionary = ROLE_FEEDBACK.get(role, ROLE_FEEDBACK["CM"])
	var translated: Dictionary = role_tips.get(action, {})
	return String(translated.get(language, translated.get("fr", "")))

## Return tactical moments appropriate for the selected player's role.
static func tactical_scenarios_for(team_size: int, position_id: String) -> Array[Dictionary]:
	var position := position_for(team_size, position_id)
	var role := String(position.get("role", "CM"))
	var everyday: Array[Dictionary] = []
	everyday.append_array(TACTICAL_SCENARIOS)
	for scenario: Dictionary in _ported_situations():
		if String(scenario.get("theme", "")).is_empty():
			everyday.append(scenario)
	var matches: Array[Dictionary] = []
	for scenario: Dictionary in everyday:
		if String(scenario.get("role", "")) == role:
			matches.append(prepared(scenario, position))
	return matches

## Moments ported from the web game (data/situations.json), loaded once.
const SITUATIONS_PATH: String = "res://src/godot/data/situations.json"
static var _ported: Dictionary = {}

static func _ported_data() -> Dictionary:
	if _ported.is_empty():
		var file := FileAccess.open(SITUATIONS_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
		_ported = parsed if parsed is Dictionary else {"situations": [], "alternatives": {}}
	return _ported

static func _ported_situations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Variant in _ported_data().get("situations", []):
		if item is Dictionary:
			result.append(item)
	return result

## Other good spots for a moment (web ALTS), keyed by role, state and ball.
static func alternatives_for(scenario: Dictionary) -> Array:
	var ball: Variant = scenario.get("ball", [50, 70])
	var key := "%s|%s|%d,%d" % [scenario.get("role", ""), scenario.get("state", ""), int(ball[0]), int(ball[1])]
	return (_ported_data().get("alternatives", {}) as Dictionary).get(key, [])

## A copy of `scenario` ready for the player at `position`: alternatives
## added, and mirrored left/right for a player on the right (x > 50); a
## central player (x = 50) gets either side at random, like the web game.
static func prepared(scenario: Dictionary, position: Dictionary) -> Dictionary:
	var item := scenario.duplicate(true)
	if not item.has("alternatives"):
		var alternatives := alternatives_for(scenario)
		if not alternatives.is_empty():
			item["alternatives"] = alternatives.duplicate(true)
	var x := float(position.get("x", 50.0))
	if x > 50.0 or (is_equal_approx(x, 50.0) and randf() < 0.5):
		item = mirrored(item)
	return item

## The same moment seen from the other side of the pitch (x -> 100 - x).
static func mirrored(scenario: Dictionary) -> Dictionary:
	var item := scenario.duplicate(true)
	for key: String in ["ball", "target"]:
		if item.get(key) is Array and (item[key] as Array).size() >= 2:
			item[key] = [100.0 - float(item[key][0]), float(item[key][1])]
	for key: String in ["decoys", "alternatives", "forced_opponents", "mates", "players_us", "players_them"]:
		if item.get(key) is Array:
			var points: Array = []
			for point: Variant in item[key]:
				points.append([100.0 - float(point[0]), float(point[1])] if point is Array and point.size() >= 2 else point)
			item[key] = points
	item["mirrored"] = not bool(scenario.get("mirrored", false))
	return item
