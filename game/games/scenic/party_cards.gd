extends RefCounted
## What Party mode adds to each story: secret goals, ventures, votes, quests, mini-game
## dressing and its own words. The events, classes and homes come from cards_*.gd.
## fx works as in content.gd. {t} {m} {b} {r} in a goal: the target, the same as money, the
## most you may own, and how many slices of work are allowed.
const Content := preload("res://games/scenic/content.gd")

static func of(id: String) -> Dictionary:
	return {"life": _life, "fantasy": _fantasy, "space": _space}[id].call()

static func _v(title: String, text: String, both: Dictionary, alone: Dictionary, out: Dictionary, recap: String) -> Dictionary:
	return {"title": title, "text": text, "both": both, "alone": alone, "out": out, "recap": recap}

static func _q(id: String, name: String, note: String, prize: Dictionary, recap: String) -> Dictionary:
	return {"id": id, "name": name, "note": note, "prize": prize, "recap": recap}

## The same ten goals with other names. Bots read want: what to chase, by effect or space.
static func _goals(names: Dictionary, work: String, fun: String) -> Array:
	var texts := {
		"early": "Spend {r} or less time on %s in the last quarter and finish worth {m}, home included." % work,
		"hats": "Win at least {t} quests.", "loyal": "Reach level {t}.", "story": "Land on at least {t} %s spaces." % fun}
	return Content.GOALS.map(func(g):
		var out: Dictionary = g.merged({"name": names[g.id]}, true)
		if texts.has(g.id):
			out.text = texts[g.id]
		if g.id == "loyal":
			out.want = {"xp": 2.6}
		return out)

## An adventure's neighborhoods reward a type of space here, like those of a normal life.
static func _perks(hoods: Array) -> Array:
	var give := {"people": [{"bonds": 2}, {"health": 2}], "money": [{"money": 3}, {"money": 3}], "health": [{"health": 2}, {"joy": 2}], "fun": [{"joy": 2}, {"energy": 1}], "work": [{"xp": 2}, {"fame": 1}]}
	var seen := {}
	return hoods.map(func(h):
		seen[h.type] = seen.get(h.type, -1) + 1
		return h.merged({"fx": give[h.type][seen[h.type] % 2]}, true))

static func _life() -> Dictionary:
	return {
		"chapters": ["Early Twenties", "Settling Down", "Building Years", "Midlife", "Second Wind", "Retirement"],
		"chapters_short": Content.STAGES, "recap": Content.RECAP_OPEN, "goals": Content.GOALS, "hoods": Content.HOODS,
		"ventures": Content.ventures(), "votes": Content.votes(),
		"spaces": {},
		"minigames": {},
		"decoys": ["Doorbell!", "Phone!", "Cat!"],
		"words": {"work": "Work", "week": "%s's week", "begin": "Start life", "study": "Study first", "living": "Rent and life cost", "train": "",
			"renting": "renting", "rent": "Keep renting", "sell": "Sell and rent", "moving": "Moving day: homes give a perk and save %s rent a round", "buy": "Boxes everywhere. It's yours.", "stay": "No boxes, no fuss.", "sold": "Sold. You travel light.",
			"vote": "town vote", "spoken": "The town has spoken: ", "party": "Block party", "won": "They'll talk about it all winter.", "lost": "The snacks were excellent.",
			"stay_or_go": "Your boss wants to know if you're staying. Somebody else has made you an offer.", "gate": "First through the gate. A long lunch in the sun.", "deal": "A deal is brewing. Hold that thought.", "want": "{w} want the {j} job", "goes": "The {j} job goes to {w}",
			"hired": "You got it! You're now a %s.", "missed": "Good interview, wrong day. You leave with a little experience and a story.", "hired_head": "Hired", "listing": "Hiring: %s, base pay %d."}}

static func _fantasy() -> Dictionary:
	return {
		"goals": _goals({"early": "Hang Up the Sword", "broke": "Sung but Penniless", "mattress": "Dragon's Hoard", "table": "The Long Table", "ox": "Troll's Constitution", "laugh": "Last One Laughing", "hats": "Hero for Hire", "loyal": "Born to Level", "level": "The Golden Mean", "story": "Off the Map"}, "questing", "Side Path"),
		"hoods": _perks([{"name": "Greenmill", "type": "health", "art": "windmill"}, {"name": "Ashen Keep", "type": "money", "art": "castle"}, {"name": "Mushroom Hollow", "type": "fun", "art": "mushroom"}, {"name": "The Standing Stones", "type": "work", "art": "stones"}, {"name": "Crystal Dell", "type": "fun", "art": "crystal"}, {"name": "Wizard's Needle", "type": "work", "art": "wizard"}, {"name": "Lantern Market", "type": "people", "art": "lantern"}, {"name": "Pinecone Pass", "type": "health", "art": "pines"}, {"name": "Fisher's Rest", "type": "people", "art": "harbor"}]),
		"quests": [
			_q("escort", "Escort the Royal Goose", "It bites nobles. It bites everyone.", {"money": 8, "joy": 2}, "escorted a royal goose across three counties"),
			_q("well", "What's in the Well?", "It sings at night. Slightly flat.", {"fame": 2, "joy": 3}, "found out what was singing in the well"),
			_q("crown", "The Missing Crown", "The king suspects everybody, including the chair.", {"money": 7, "fame": 1}, "found the king's crown under the king"),
			_q("herb", "Moonpetal by Dawn", "It blooms for an hour, on a cliff, in the wind.", {"health": 5, "bonds": 2}, "picked a moonpetal from a cliff at dawn"),
			_q("bridge", "Hold the Bridge", "You only have to hold it until lunch.", {"fame": 3, "xp": 3}, "held a bridge until lunchtime"),
			_q("letter", "A Letter for the Giant", "He can't read. Do the voices.", {"bonds": 5, "joy": 1}, "read a letter aloud to a giant"),
			_q("tax", "Collect From the Troll", "Forty years of unpaid bridge tax.", {"money": 11}, "collected forty years of tax from a troll"),
			_q("egg", "Mind the Egg", "It's warm and it hums. Don't name it.", {"joy": 4, "bonds": 2}, "hatched something and named it at once"),
			_q("library", "The Overdue Spellbook", "It has been out for two centuries and doesn't want to go back.", {"xp": 6, "fame": 1}, "returned a spellbook two centuries late"),
			_q("rats", "Rats in the Cellar", "Everyone starts here. These ones have a union.", {"money": 6, "bonds": 2}, "negotiated with the cellar rats")],
		"ventures": [
			_v("The Two-Key Chest", "It has two locks, and you each found a key.", {"money": 10, "bonds": 2}, {"money": -3}, {"joy": 1}, "opened a two-key chest with {o}"),
			_v("Share a Dragon", "She'll carry two. She insists on two.", {"joy": 5, "fame": 2}, {"health": -3, "fame": 1}, {"health": 1}, "shared a dragon ride with {o}"),
			_v("Blood Brothers", "It's mostly beetroot juice, but the oath is real.", {"bonds": 6, "health": -1}, {"joy": -2, "fame": 1}, {"health": 1}, "swore a beetroot oath with {o}"),
			_v("Tavern for Sale", "The sign says 'Under New Management'. It could be you.", {"money": 8, "joy": 3}, {"money": -5}, {"joy": 1}, "ran a tavern with {o} and drank the profits"),
			_v("The Ballad of Us", "A bard will sing about you both, or about neither.", {"fame": 4, "money": 2}, {"fame": 1, "joy": -2}, {"money": 2}, "got a ballad written about themselves and {o}"),
			_v("Hot Spring, Cold Troll", "One distracts him while the other runs the bath.", {"health": 5, "bonds": 2}, {"health": -2, "joy": 1}, {"money": 2}, "stole a troll's bath with {o}"),
			_v("Map in Two Halves", "You have the left half. Guess who has the right.", {"money": 7, "fame": 2}, {"money": -4, "joy": 1}, {"joy": 1}, "followed half a map each with {o}"),
			_v("Matching Capes", "Two for one, today only.", {"joy": 4, "bonds": 3}, {"money": -3}, {"money": 1}, "wore matching capes with {o}")],
		"votes": [
			{"title": "The Tower", "text": "{n} has been alone in the tower for weeks. Why?", "a": ["Forbidden magic", {"fame": 3, "health": -2}, "meddled with forbidden magic"], "b": ["A very long bath", {"health": 3, "joy": 1}, "took the longest bath in the kingdom"]},
			{"title": "The Harvest Feast", "text": "The feast needs a guest of honor. The village looks at {n}.", "a": ["Crown of corn", {"fame": 3, "money": -3}, "was crowned with corn"], "b": ["Pie target", {"bonds": 4, "joy": -1}, "took forty pies to the face for the village"]},
			{"title": "A Humming Box", "text": "A raven drops a box at the feet of {n}. It hums.", "a": ["It's enchanted silver", {"money": 7}, "was mailed enchanted silver by a raven"], "b": ["It's a baby griffin", {"joy": 4, "bonds": 1}, "raised a griffin from a box"]},
			{"title": "Name the Mountain", "text": "The mapmaker has one blank spot and {n} has a name.", "a": ["The tall one", {"fame": 4}, "had a mountain named after them"], "b": ["The cozy hill", {"bonds": 4}, "had a cozy hill named after them"]},
			{"title": "Accused!", "text": "The mayor has been turned into a newt and {n} was nearby.", "a": ["Guilty", {"fame": 3, "money": -4}, "was convicted of newting the mayor"], "b": ["Hero of the newt", {"bonds": 3, "fame": 1}, "looked after the mayor while he was a newt"]},
			{"title": "The Haircut of Destiny", "text": "{n} fell asleep in the elf barber's chair.", "a": ["Braids to the knee", {"fame": 2, "joy": 2}, "wore braids to the knee"], "b": ["Shave it, sell it", {"health": 1, "money": 5}, "sold their own hair to a wigmaker"]},
			{"title": "A Season Away", "text": "The village will pay to send {n} somewhere. Where?", "a": ["Silent monks", {"health": 4, "joy": -1}, "spent a season with the silent monks"], "b": ["Jester school", {"joy": 4, "money": -2}, "graduated from jester school"]},
			{"title": "The Mummers' Play", "text": "The play needs {n}. Which part?", "a": ["The dragon", {"fame": 2, "joy": 2}, "played a terrifying dragon"], "b": ["A tree", {"bonds": 3, "joy": 1}, "was the most convincing tree in the kingdom"]}],
		"spaces": {"partner": {"name": "Shared Quest", "hint": "A deal with another player. Trust optional.", "icon": "partner"}, "job": {"hint": "Sign up for this round's quest. Rivals may too."},
			"gate": {"name": "City Gate", "hint": "Arrive early: +4 joy, +1 energy."}},
		"minigames": {"toast": ["Campfire Toast", "Press once to lift your toast off the fire. Closest to golden wins."], "airbed": ["Bag of Winds", "Tap to fill your enchanted bed. Biggest wins, but too much and it bursts."], "kettle": ["The Witch's Kettle", "Press when the kettle whistles. Ignore everything else."]},
		"decoys": ["Owl!", "Goblin!", "Bats!"],
		"words": {"work": "Quests", "week": "%s's week", "begin": "Set out", "study": "Train first", "living": "Food and lodging cost", "train": "Practice on a straw dummy",
			"renting": "sleeping under the stars", "rent": "Keep camping", "sell": "Sell and camp", "moving": "Strongholds give a perk and save %s lodging a round", "buy": "The keys weigh more than you do.", "stay": "No packing, no fuss.", "sold": "Sold. You travel light.",
			"vote": "village vote", "spoken": "The village has spoken: ", "party": "Village fair", "won": "There will be a song about it.", "lost": "The pies were excellent.",
			"gate": "First through the gate. The guards share their lunch.", "deal": "A bargain is brewing. Hold that thought.", "want": "{w} want the quest: {j}", "goes": "{j} goes to {w}",
			"hired": "You did it! They cheered all the way home.", "missed": "Somebody got there first. You still learned a thing or two.", "hired_head": "Quest complete", "listing": "Posted: %s."}}

static func _space() -> Dictionary:
	return {
		"goals": _goals({"early": "Autopilot", "broke": "Famous and Broke", "mattress": "Moon Money", "table": "One Big Crew", "ox": "Built for Gravity", "laugh": "Laughing Gas", "hats": "Mission Ace", "loyal": "Rising Star", "level": "Perfect Orbit", "story": "Uncharted"}, "duty", "Anomaly"),
		"hoods": _perks([{"name": "Launch Point", "type": "work", "art": "rocket"}, {"name": "Bubble City", "type": "people", "art": "domes"}, {"name": "Crystal Flats", "type": "fun", "art": "crystal"}, {"name": "The Listening Dish", "type": "work", "art": "dish"}, {"name": "Saucer Springs", "type": "fun", "art": "saucer"}, {"name": "Glowcap Grove", "type": "health", "art": "mushroom"}, {"name": "Monolith Row", "type": "money", "art": "stones"}, {"name": "Observatory Hill", "type": "people", "art": "dome"}]),
		"quests": [
			_q("probe", "Fetch the Lost Probe", "It's still sending birthday greetings.", {"money": 8, "joy": 2}, "brought a lost probe home for its birthday"),
			_q("rescue", "Distress Call", "A cruise ship is out of ice. Hurry.", {"fame": 2, "bonds": 3}, "rescued a cruise ship that had run out of ice"),
			_q("survey", "Name That Planet", "Ninety planets, one clipboard.", {"xp": 6, "fame": 1}, "named ninety planets in an afternoon"),
			_q("cargo", "Urgent Cheese Run", "It gets stronger by the hour.", {"money": 11}, "outran a cheese across the galaxy"),
			_q("peace", "Peace Talks", "They communicate by sneezing. So, now, do you.", {"bonds": 5, "joy": 1}, "sneezed two planets into peace"),
			_q("garden", "Water the Station Garden", "It has learned to ask.", {"health": 5, "joy": 2}, "watered a garden that said thank you"),
			_q("storm", "Fly Through the Ion Storm", "Somebody has to, and the shuttle is pointed that way.", {"fame": 3, "xp": 3}, "flew through an ion storm with their eyes shut"),
			_q("zoo", "The Floating Zoo", "All the cages opened at once.", {"joy": 4, "bonds": 2}, "herded a floating zoo back into its cages"),
			_q("clock", "Fix the Station Clock", "Everybody has been late since Tuesday.", {"money": 7, "xp": 2}, "fixed the clock and made everybody early"),
			_q("relic", "The Humming Relic", "It's old, it's glowing and it knows your tune.", {"fame": 2, "money": 5}, "hummed along with an ancient relic")],
		"ventures": [
			_v("Two-Seat Racer", "It needs a pilot and somebody to scream directions.", {"fame": 3, "joy": 4}, {"joy": -2, "fame": 2}, {"money": 2}, "raced a two-seater with {o} screaming directions"),
			_v("Asteroid, Slightly Used", "Full of platinum, according to the seller's cousin.", {"money": 10, "bonds": 2}, {"money": -4}, {"joy": 1}, "mined an asteroid with {o}"),
			_v("Share the Last Pod", "It's a one-person pod. You both know it.", {"bonds": 6, "health": -1}, {"health": 1, "joy": -3}, {"joy": 1}, "shared a one-person pod with {o}"),
			_v("Orbital Noodle Bar", "Open all night. It's always night.", {"money": 8, "joy": 3}, {"money": -5}, {"health": 1}, "ran an orbital noodle bar with {o}"),
			_v("The Broadcast", "Two voices, one galaxy, nothing prepared.", {"fame": 4, "money": 3}, {"fame": 1, "joy": -2}, {"joy": 1}, "hosted a galaxy-wide broadcast with {o}"),
			_v("Zero-G Yoga", "You need a partner or you drift off.", {"health": 5, "bonds": 2}, {"health": -1, "joy": -1}, {"money": 2}, "learned zero-gravity yoga with {o}"),
			_v("Adopt an Alien", "It imprints on two people or on nobody.", {"joy": 4, "bonds": 4, "money": -2}, {"bonds": -1, "fame": 1}, {"joy": 1}, "raised an alien with {o}"),
			_v("The Long Nap", "Cryo pods, buy one, freeze one free.", {"health": 4, "money": 4}, {"money": -3, "health": 1}, {"joy": 1}, "slept through eleven years next to {o}")],
		"votes": [
			{"title": "Cargo Bay Nine", "text": "{n} has locked cargo bay nine for weeks. What's in there?", "a": ["A homemade warp drive", {"fame": 3, "health": -2}, "tested a homemade warp drive indoors"], "b": ["A secret beach", {"health": 3, "joy": 1}, "built a secret beach in cargo bay nine"]},
			{"title": "Founders' Day", "text": "The station needs a mascot. The crew looks at {n}.", "a": ["Full costume", {"fame": 3, "money": -3}, "was the station mascot for a day"], "b": ["Zero-G dunk tank", {"bonds": 4, "joy": -1}, "was chased by a floating dunk tank"]},
			{"title": "Unmarked Crate", "text": "A crate arrives for {n}. It's purring.", "a": ["It's a rare engine", {"money": 7}, "was sent a very rare engine"], "b": ["It's a space kitten", {"joy": 4, "bonds": 1}, "was mailed a space kitten"]},
			{"title": "Name the Comet", "text": "A new comet needs a name and {n} has one spare.", "a": ["The big comet", {"fame": 4}, "had a comet named after them"], "b": ["The mess hall", {"bonds": 4}, "had the mess hall named after them"]},
			{"title": "Gravity's Off", "text": "Somebody leaned on the gravity switch. {n} was the closest.", "a": ["They did it", {"fame": 3, "money": -4}, "was blamed for the day without gravity"], "b": ["They fixed it", {"bonds": 3, "fame": 1}, "turned the gravity back on"]},
			{"title": "Robot Barber", "text": "{n} fell asleep in front of the robot barber.", "a": ["Nebula dye", {"fame": 2, "joy": 2}, "had hair the color of a nebula"], "b": ["Aerodynamic", {"health": 1, "money": 5}, "became the most aerodynamic person aboard"]},
			{"title": "Shore Leave", "text": "Everyone chips in to send {n} away. Where to?", "a": ["The Quiet Moon", {"health": 4, "joy": -1}, "spent a week on the Quiet Moon"], "b": ["The Giggle Nebula", {"joy": 4, "money": -2}, "came back from the Giggle Nebula still giggling"]},
			{"title": "Movie Night", "text": "The crew is shooting a film. Who does {n} play?", "a": ["The villain", {"fame": 2, "joy": 2}, "stole a film as its villain"], "b": ["Asteroid number two", {"bonds": 3, "joy": 1}, "gave a moving performance as asteroid number two"]}],
		"spaces": {"partner": {"name": "Joint Mission", "hint": "A deal with another player. Trust optional.", "icon": "partner"}, "job": {"hint": "Sign up for this round's mission. Rivals may too."},
			"gate": {"name": "Docking Ring", "hint": "Arrive early: +4 joy, +1 energy."}},
		"minigames": {"toast": ["Reactor Toast", "Press once to pop your toast. Closest to golden wins."], "airbed": ["Inflatable Bunk", "Tap to pump it up. Biggest bunk wins, but too much and it bursts."], "kettle": ["Wait for the Boiler", "Press when the kettle whistles. Ignore everything else."]},
		"decoys": ["Airlock!", "Comet!", "Alien!"],
		"words": {"work": "Duty", "week": "%s's week", "begin": "Lift off", "study": "Study first", "living": "Air and noodles cost", "train": "Run the simulator",
			"renting": "bunking aboard", "rent": "Keep the bunk", "sell": "Sell and bunk", "moving": "Colony plots give a perk and save %s a round", "buy": "You plant a flag and a fern.", "stay": "No packing, no fuss.", "sold": "Sold. You travel light.",
			"vote": "crew vote", "spoken": "The crew has spoken: ", "party": "Deck party", "won": "It's on the ship's news all week.", "lost": "The floating snacks were excellent.",
			"gate": "First to dock. Noodles with a view.", "deal": "A mission is being planned. Hold that thought.", "want": "{w} want the mission: {j}", "goes": "{j} goes to {w}",
			"hired": "Mission complete! The whole deck is clapping.", "missed": "Another ship got the call. You still learned a thing or two.", "hired_head": "Mission complete", "listing": "Posted: %s."}}
