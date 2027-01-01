extends RefCounted
## The normal life: childhood, a career, a family, retirement.
## Most grown-up cards are shared with Party mode and live in content.gd.
const Content := preload("res://games/scenic/content.gd")

static func _c(a: String, fx: Dictionary, out: String, recap: String, extra := {}) -> Dictionary:
	return Content._c(a, fx, out, recap, extra)

static func _e(id: String, type: String, lo: int, hi: int, title: String, text: String, choices: Array) -> Dictionary:
	return Content._e(id, type, lo, hi, title, text, choices)

static func story() -> Dictionary:
	return {
		"kind": "life", "world": "life", "name": "A Normal Life", "note": "Grow up, pick a career, raise a family, retire. The classic spaces.",
		"cash": "$%dk", "level": "rank %d",
		"words": {"pay": "Salary", "payday": "Payday", "nohome": "Renting", "married": "married", "kid": "1 child", "kids": "%d children", "kin": "Family", "home": "Home", "cash": "Cash", "start": "Which job?", "start_note": "Something to tide you over until graduation.", "start_head": "Somebody's hiring teenagers", "over": "Journey's end", "career": "career", "stop": "where everybody stops"},
		"chapters": ["Childhood", "Teenage Years", "Early Twenties", "Building Years", "Midlife", "Retirement"],
		"chapters_short": ["Growing Up", "Building Years", "Midlife", "Retirement"],
		"recap": ["Growing up, {n} ", "While building a life, {n} ", "In midlife, {n} ", "In retirement, {n} "],
		"first_roads": [
			[["School Road", "Hit the books and choose a better career at graduation."], ["Paper Round", "Earn pocket money now. Pick one of two jobs."]],
			[["Coast Road", "The long way round, with sea air and good company."], ["Expressway", "Fewer stops, quick money, no view."]],
			[["Family Lane", "Picket fences, small shoes and somebody's dog."], ["Career Drive", "Corner offices all the way."]],
			[["Old Highway", "Paved, peaceful, sensible."], ["WOW Road", "Short and reckless. Big wins or big trouble."]]],
		"road_names": [
			["Treehouse Trail", "Puddle Lane", "Bicycle Way", "Skylark Road", "Seaside Drive", "Maple Avenue", "Lantern Street", "Picnic Road", "Orchard Way", "Harbor Walk", "Sunday Drive", "Meadow Lane", "Canal Road", "Old Mill Way", "Willow Bend", "Evening Road"],
			["Shortcut Past the Dog", "Gap in the Fence", "Corner Shop Dash", "Back Alley", "Ring Road", "Office Mile", "Toll Bridge", "Airport Link", "Night Bus Route", "Market Cut", "Express Lane", "Tunnel Road", "Freight Line", "Commuter Pass", "Flyover", "Fast Lane"]],
		"road_notes": {
			"kid": ["The long way home, which is the best way.", "Quick, and only slightly forbidden."],
			"coast": ["The long way round, with sea air and good company.", "Fewer stops, quick money, no view."],
			"family": ["Picket fences, small shoes and somebody's dog.", "Corner offices all the way."],
			"wow": ["Paved, peaceful, sensible.", "Short and reckless. Big wins or big trouble."]},
		"spaces": {},
		"novice": {"id": "kid", "name": "Kid", "pay": 1, "stage": 0, "fx": {"joy": 1}, "note": "Pocket money and grazed knees."},
		"student": {"id": "student", "name": "Student", "pay": 1, "stage": 0, "fx": {"money": -2, "joy": -1}, "note": "Broke now, better offers at graduation."},
		"starters": [
			{"id": "papers", "name": "Paper Courier", "pay": 3, "stage": 0, "fx": {}, "note": ""},
			{"id": "lemon", "name": "Lemonade Tycoon", "pay": 2, "stage": 0, "fx": {"joy": 1}, "note": ""},
			{"id": "dogs", "name": "Dog Walker", "pay": 2, "stage": 0, "fx": {"health": 1}, "note": ""},
			{"id": "sitter", "name": "Babysitter", "pay": 2, "stage": 0, "fx": {"bonds": 1}, "note": ""},
			{"id": "arcade", "name": "Arcade Attendant", "pay": 1, "stage": 0, "fx": {"fame": 1, "joy": 1}, "note": ""},
			{"id": "lawns", "name": "Lawn Mogul", "pay": 4, "stage": 0, "fx": {"joy": -1}, "note": ""}],
		"careers": Content.CAREERS, "homes": [], "hoods": Content.HOODS,
		"cards": {
			"payday": ["Right on Payday!", "You stopped exactly on it. The boss is in a very good mood.", "Pocket the bonus", "Crisp notes. Lovely.", "", "Buy everyone lunch", "Twelve orders of dumplings.", "bought everyone dumplings"],
			"family": ["Room for One More?", "The back seat has been looking rather empty.", "Welcome a child", "Tiny shoes. Enormous opinions.", "welcomed a child", "Adopt a cat", "The cat allows it.", "adopted a cat that ran the household"],
			"full": ["The Whole Gang", "There are shoes everywhere and every single chair is taken.", "Cook for all of them", "Nobody left hungry. Nobody left.", "cooked for the whole noisy gang", "Hide in the shed", "Forty glorious minutes.", "hid in the shed from their own family"],
			"race": ["Drag Race!", "{r} pulls up beside you at the lights and revs.", "Race them", "{r} pays up. Reluctantly.", "beat {r} in a drag race", "You stalled. Magnificently.", "stalled in a drag race against {r}", "Share a coffee", "You swap engine stories.", "made friends with {r} at a red light"],
			"grad": ["Graduation Day", "The hat goes up. Two places want you.", "You're a %s now."],
			"grad_work": ["Out of School at Last", "You've been earning since you were small, and somebody noticed.", "You're a %s now."],
			"wedding": ["The Big Question", "Someone wonderful is waiting under the arch. Say yes and every other player brings a $2k gift.", "Say yes", "Everyone cried. The cake leaned.", "got married under a leaning cake", "Stay happily single", "The whole bed. Every night.", "stayed happily single"],
			"promote": ["The Big Review", "Years of work, one meeting and a plate of biscuits.", "You're a %s now.", "Take a year off", "You forgot your own password.", "took a legendary year off"],
			"retire": ["Retirement!", "How will you spend it?", "Cottage by the sea", "The kettle's always on.", "retired to a cottage by the sea", "Open a tiny shop", "You sell exactly one kind of jam.", "opened a tiny jam shop"]},
		"rests": [
			_e("r1", "cross", 0, 3, "Diner at the Crossroads", "Last stop before the road splits. The cook asks how life has been so far.", [_c("Pie and a long chat", {"joy": 5, "bonds": 4}, "Two slices. No regrets.", "told a whole life story over pie"), _c("Coffee and the business pages", {"money": 9}, "You spotted a typo worth nine thousand.", "got rich off a typo in the business pages")]),
			_e("r2", "cross", 0, 3, "The County Fair", "A big wheel, a brass band and a pig with its own fan club.", [_c("Ride everything twice", {"joy": 7, "bonds": 2}, "You can't feel your legs. Wonderful.", "rode every ride at the fair twice"), _c("Enter the pie contest", {"fame": 3, "health": 2}, "Blue ribbon. Blueberry shirt.", "won a blue ribbon for pie")]),
			_e("r3", "cross", 0, 3, "Hot Springs Motel", "Steam, silence and a towel folded like a swan.", [_c("Soak until wrinkly", {"health": 7, "joy": 2}, "You are ninety percent soup.", "soaked in a hot spring until wrinkly"), _c("Fix their boiler", {"money": 8, "xp": 1}, "They pay in cash and swans.", "fixed a motel boiler for cash and swans")]),
			_e("r4", "cross", 0, 3, "The Night Train", "Everyone shares one carriage and one very large cheese.", [_c("Stay up talking", {"bonds": 7, "joy": 2}, "You got off with six new friends.", "made six friends on a night train"), _c("Study the timetable", {"xp": 3, "money": 6}, "You now run the 6:40.", "accidentally took charge of the 6:40 train")]),
			_e("r5", "cross", 0, 3, "Lookout Point", "You can see the whole road from here. Some of it even makes sense.", [_c("Sit a while", {"joy": 4, "health": 4}, "The sandwich tasted of victory.", "watched the whole road from Lookout Point"), _c("Charge for the telescope", {"money": 9}, "One coin, one minute.", "rented out a telescope at Lookout Point")])],
		"wow": [
			["The Cliffside Shortcut", "The sign says 'Probably fine'. The paint is still wet.",
				_c("Floor it", {"money": 36, "joy": 4}, "You flew. Somebody filmed it and paid you.", "jumped a canyon on purpose", {"odds": 0.55, "fail": {"money": -5, "health": -3}, "fail_out": "You parked in a tree.", "fail_recap": "parked in a tree"}),
				_c("Go around", {"joy": 2, "money": 3}, "A very nice hedge, actually.", "admired a hedge")],
			["Half a Treasure Map", "The other half is a menu. Both look promising.",
				_c("Start digging", {"money": 42}, "Clunk. A chest!", "dug up actual treasure", {"odds": 0.5, "fail": {"money": -5, "joy": 3}, "fail_out": "You found a septic tank.", "fail_recap": "dug up a septic tank"}),
				_c("Sell the map", {"money": 6}, "Now it's someone else's hole.", "sold half a treasure map")],
			["Karaoke on the Volcano", "The crowd is warm. So is the floor.",
				_c("Sing the high note", {"fame": 15, "joy": 6}, "The mountain gave you a rumbling ovation.", "got an ovation from a volcano", {"odds": 0.55, "fail": {"joy": -2, "fame": 2}, "fail_out": "The mountain left early.", "fail_recap": "was walked out on by a volcano"}),
				_c("Hum along at the back", {"bonds": 5}, "You made friends in row nine.", "hummed backup on a volcano")],
			["The Humming Garage", "It hums. The door is open a tiny bit.",
				_c("Open it", {"money": 30, "fame": 4}, "A lost prototype! It was worth a fortune.", "found a lost prototype in a humming garage", {"odds": 0.55, "fail": {"money": -6, "joy": 4}, "fail_out": "Bees. So many bees.", "fail_recap": "opened a garage full of bees"}),
				_c("Leave it humming", {"health": 4}, "You slept wonderfully.", "wisely left a garage alone")],
			["The Goat at the Toll Bridge", "The goat wants double or nothing.",
				_c("Play the goat", {"money": 40}, "The goat pays its debts.", "beat a goat at cards", {"odds": 0.5, "fail": {"money": -7, "bonds": 4}, "fail_out": "The goat had four aces.", "fail_recap": "lost at cards to a goat"}),
				_c("Pay the toll", {"money": -1, "bonds": 5}, "A nod of respect between professionals.", "earned the respect of a goat")]],
		"events": Content.events() + _childhood() + _more()}

## Age -1 means these only turn up before graduation.
static func _childhood() -> Array:
	return [
		_e("k_spell", "school", -1, -1, "The Spelling Bee", "Your word is 'onomatopoeia'. The hall is very quiet.", [_c("Go for it", {"fame": 2, "joy": 3}, "Every vowel, in order.", "spelled a monstrous word at age nine", {"odds": 0.6, "fail": {"joy": 1, "bonds": 2}, "fail_out": "You spelled a different word beautifully.", "fail_recap": "misspelled a word so well it became a catchphrase"}), _c("Ask for the toilet", {"joy": 3}, "You were gone for an hour.", "escaped a spelling bee through the toilets")]),
		_e("k_project", "school", -1, -1, "The Science Fair", "Your volcano is bigger than the teacher.", [_c("Add more vinegar", {"fame": 2, "joy": 2, "health": -1}, "The gym still smells of it.", "erupted a volcano over the whole gym"), _c("Follow the instructions", {"xp": 2, "joy": 2}, "Second prize and dry shoes.", "won second prize with a very tidy volcano")]),
		_e("k_lunch", "school", -1, -1, "The Lunch Trade", "You have one pudding cup. The whole canteen wants it.", [_c("Auction it", {"money": 4, "joy": 1}, "It went for two sandwiches and a watch.", "ran the canteen's first pudding auction"), _c("Share it", {"bonds": 4}, "Seven spoons, one cup.", "split a pudding cup seven ways")]),
		_e("k_note", "school", -1, -1, "A Note From the Teacher", "It's folded very, very small.", [_c("Hand it over", {"bonds": 2, "xp": 1}, "It said you were doing well.", "was outed as a good student"), _c("Paper airplane", {"joy": 4}, "It's still on the roof.", "turned a school report into an aircraft")]),
		_e("k_play", "school", -1, -1, "The School Play", "They still need a tree.", [_c("Be the best tree", {"fame": 2, "joy": 2}, "Critics called you 'very upright'.", "gave a much-praised performance as a tree"), _c("Do the lights", {"xp": 2, "bonds": 1}, "You plunged a villain into darkness.", "ran the lights and doomed a villain")]),
		_e("k_fort", "people", -1, -1, "The Blanket Fort", "It has three rooms and a strict password.", [_c("Let everyone in", {"bonds": 4, "joy": 1}, "The password was 'please'.", "ran an open-door blanket fort"), _c("Charge at the door", {"money": 3, "joy": 2}, "One biscuit per visit.", "charged admission to a blanket fort")]),
		_e("k_newkid", "people", -1, -1, "The New Kid", "They eat lunch alone and draw excellent dragons.", [_c("Sit with them", {"bonds": 5}, "You have a best friend now.", "sat down next to a lifelong friend", {"later": "l_friend", "wait": [3, 6]}), _c("Ask for a dragon", {"joy": 3, "bonds": 1}, "It's on the fridge forever.", "commissioned a dragon")]),
		_e("k_granny", "people", -1, -1, "A Week at Grandma's", "She cheats at cards and isn't sorry.", [_c("Learn her tricks", {"money": 3, "joy": 2}, "You may never play fair again.", "learned to cheat at cards from a professional grandmother"), _c("Bake with her", {"bonds": 3, "health": 1}, "The recipe says 'enough'.", "learned to bake 'enough' of everything")]),
		_e("k_sib", "people", -1, -1, "Who Broke the Vase?", "Two suspects. One is you.", [_c("Confess", {"bonds": 3, "joy": 1}, "It was ugly. They're relieved.", "confessed to a vase"), _c("Frame the dog", {"joy": 3}, "The dog has a good lawyer.", "framed a dog and nearly got away with it")]),
		_e("k_pen", "people", -1, -1, "Pen Pal", "A letter arrives from nine time zones away.", [_c("Write back at once", {"bonds": 4}, "You will write for thirty years.", "gained a pen pal for life"), _c("Send a very odd rock", {"joy": 3, "fame": 1}, "They sent an odder one.", "started an international rock war")]),
		_e("k_tree", "fun", -1, -1, "The Tallest Tree", "From the top you can see the swimming pool.", [_c("Climb it", {"joy": 5}, "You are king of everything.", "climbed the tallest tree in town", {"odds": 0.65, "fail": {"health": -2, "bonds": 3}, "fail_out": "Everyone signed the cast.", "fail_recap": "fell out of a tree and got forty signatures"}), _c("Build a house in it", {"joy": 3, "bonds": 1}, "It has a doorbell.", "built a treehouse with a doorbell")]),
		_e("k_bike", "fun", -1, -1, "No Hands!", "The hill is steep. Everybody is watching.", [_c("No hands", {"fame": 2, "joy": 2}, "Legend. Also gravel.", "went down the big hill with no hands"), _c("Teach the little ones", {"bonds": 3, "joy": 1}, "Six wobbling ducklings.", "taught half the street to ride a bike")]),
		_e("k_rocket", "fun", -1, -1, "The Cardboard Rocket", "Launch is in ten minutes. There's juice on board.", [_c("Launch", {"joy": 4, "fame": 1}, "You reached the garage.", "flew a cardboard rocket as far as the garage"), _c("Recruit a crew", {"bonds": 3, "joy": 1}, "The cat resigned in orbit.", "commanded a crew of five and a cat")]),
		_e("k_game", "fun", -1, -1, "One More Level", "It's past bedtime and the boss has one heart left.", [_c("Finish it", {"joy": 5, "health": -1}, "You won. You saw the sun rise.", "beat the final boss at sunrise"), _c("Save and sleep", {"health": 2, "joy": 1}, "A wise and terrible choice.", "went to bed one hit away from victory")]),
		_e("k_snow", "fun", -1, -1, "Snow Day", "School is closed. The hill is not.", [_c("Sledge until dark", {"joy": 4, "health": 1}, "You can't feel anything. Bliss.", "sledged until the stars came out"), _c("Shovel driveways", {"money": 4}, "Blisters and banknotes.", "ran a driveway empire on a snow day")]),
		_e("k_camp", "fun", -1, -1, "Summer Camp", "There's a lake, a legend and a very bad sandwich.", [_c("Hunt the lake monster", {"joy": 4, "fame": 1}, "It was a canoe. Or was it?", "spent a summer hunting a lake monster"), _c("Win the canoe race", {"health": 3, "joy": 1}, "You went in circles first, fastest.", "won a canoe race mostly in circles")]),
		_e("k_tooth", "health", -1, -1, "Wobbly Tooth", "It's hanging on by pure stubbornness.", [_c("Tie it to a door", {"joy": 2, "money": 2}, "Slam. Gone. Profit.", "lost a tooth to a door for money"), _c("Wait it out", {"health": 2, "joy": 1}, "It left in an apple.", "left a tooth in an apple")]),
		_e("k_swim", "health", -1, -1, "The Deep End", "Everyone says it's fine. Everyone is taller.", [_c("Jump in", {"health": 3, "joy": 1}, "You float! Who knew?", "jumped into the deep end and floated"), _c("Practice first", {"health": 2, "xp": 1}, "Kick, kick, breathe.", "learned to swim the sensible way")]),
		_e("k_veg", "health", -1, -1, "The Standoff", "You may leave the table when the sprouts are gone.", [_c("Eat them", {"health": 4, "joy": -1}, "They were fine. Tell nobody.", "ate the sprouts and told nobody"), _c("Outlast your parents", {"joy": 3}, "They blinked at nine.", "won a three-hour standoff over sprouts")]),
		_e("k_team", "health", -1, -1, "Picked Last", "The team is one short. You're very short.", [_c("Play anyway", {"health": 2, "bonds": 2}, "You blocked a goal with your face.", "saved a match with their own face"), _c("Be the mascot", {"joy": 2, "fame": 1}, "A chicken. A loud one.", "was a deafening team mascot")]),
		_e("k_stand", "money", -1, -1, "The Lemonade Stand", "It's thirty-four degrees and you own the only lemon.", [_c("Raise the price", {"money": 6, "bonds": -1}, "Economics!", "learned about monopolies from a lemon"), _c("Free refills", {"bonds": 2, "money": 2}, "The queue goes round the block.", "ran the most beloved lemonade stand in town")]),
		_e("k_piggy", "money", -1, -1, "The Piggy Bank", "It rattles. The hammer is right there.", [_c("Smash it", {"money": 4, "joy": 1}, "Mostly buttons, but some coins.", "smashed a piggy bank full of buttons"), _c("Keep saving", {"money": 2, "xp": 1}, "The pig is heavier and wiser.", "showed alarming financial discipline")]),
		_e("k_cards", "money", -1, -1, "The Shiny One", "Someone offers you a holographic newt for your whole collection.", [_c("Trade", {"money": 7}, "It's worth more than the car.", "traded a shoebox of cards for a priceless newt", {"odds": 0.5, "fail": {"joy": 1}, "fail_out": "It was glitter glue.", "fail_recap": "was swindled with glitter glue"}), _c("Keep your cards", {"joy": 3}, "You love every boring one.", "stayed loyal to a shoebox of cards")]),
		_e("k_chores", "money", -1, -1, "Chore Chart", "There's a gold star and a coin in it.", [_c("Do the lot", {"money": 4, "joy": -1}, "Even behind the fridge.", "cleaned behind a fridge for money"), _c("Hire your cousin", {"money": 2, "joy": 1}, "Management suits you.", "subcontracted their own chores")]),
		_e("k_arcade", "money", -1, -1, "One Last Coin", "The claw machine has a wallet in it.", [_c("Use the coin", {"money": 6}, "Got it! There's a reward.", "won a wallet from a claw machine", {"odds": 0.5, "fail": {"joy": 2}, "fail_out": "You won a small frog instead.", "fail_recap": "won a small frog from a claw machine"}), _c("Keep the coin", {"money": 1, "joy": 1}, "It's lucky now.", "kept a lucky coin")])]

static func _more() -> Array:
	return [
		_e("l_friend", "later", 0, 3, "The Dragon Artist", "The new kid from school is famous now, and never forgot who sat with them.", [_c("Accept a painting", {"money": 10, "joy": 1}, "It's a dragon. It looks like you.", "was painted as a dragon by an old school friend"), _c("Just have lunch", {"bonds": 5, "joy": 2}, "Same table. Same sandwiches.", "had lunch at the old school table")]),
		_e("w_desk", "work", 0, 3, "The Standing Desk", "It goes up. It doesn't go down.", [_c("Work from a ladder", {"fame": 2, "joy": 2}, "Clients call it 'visionary'.", "ran meetings from the top of a ladder"), _c("Trade it for a sofa", {"joy": 2, "health": 1}, "Best quarter ever.", "replaced a desk with a sofa")]),
		_e("w_client", "work", 0, 3, "The Impossible Client", "They want it 'bigger, but smaller'.", [_c("Give them exactly that", {"money": 6, "xp": 1}, "They wept with joy. So did you.", "delivered something bigger but smaller"), _c("Ask what they mean", {"bonds": 3, "xp": 1}, "Nobody ever had.", "asked a client one good question")]),
		_e("w_lift", "work", 0, 3, "Stuck With the Boss", "One elevator, two people, no signal.", [_c("Pitch your big idea", {"money": 8}, "She signed it on the wall.", "pitched an idea in a stuck elevator", {"odds": 0.55, "fail": {"joy": -1, "xp": 2}, "fail_out": "She has the same idea. It's hers now.", "fail_recap": "lost an idea in an elevator"}), _c("Play I Spy", {"bonds": 3, "joy": 1}, "'Something beginning with W.' Wall.", "played I Spy with the boss for an hour")]),
		_e("p_wrong", "people", 0, 3, "Wrong Number", "The caller is ninety, lonely and very funny.", [_c("Stay on the line", {"bonds": 4, "joy": 1}, "She calls every Sunday now.", "was adopted by a wrong number"), _c("Write down her jokes", {"fame": 2, "joy": 2}, "Your act is a hit.", "built a comedy act out of a wrong number")]),
		_e("p_band", "people", 0, 3, "The Street Party", "Tables in the road and eleven potato salads.", [_c("Judge the salads", {"joy": 3, "bonds": 1}, "You have enemies now, but full ones.", "judged eleven potato salads"), _c("Bring the speakers", {"fame": 2, "bonds": 2}, "Even the police danced.", "got the police to dance")]),
		_e("p_move", "people", 0, 3, "Help Me Move?", "Five floors. One piano.", [_c("Lift with your legs", {"bonds": 4, "health": -1}, "It's in. It's also stuck.", "carried a piano up five floors"), _c("Send pizza", {"money": -2, "bonds": 3, "joy": 1}, "Morale was the real piano.", "helped with a move by sending pizza")]),
		_e("f_map", "fun", 0, 3, "Scenic Detour", "The sign just says 'Worth it'.", [_c("Follow it", {"joy": 5, "money": -1}, "It was.", "followed a sign that said 'Worth it'"), _c("Photograph the sign", {"fame": 2, "joy": 1}, "It's on ten thousand mugs.", "made a road sign famous")]),
		_e("f_hot", "fun", 0, 3, "Hot Air Balloon", "The pilot seems new.", [_c("Get in", {"joy": 6, "money": -2}, "You landed in a wedding. They fed you.", "landed a balloon in the middle of a wedding", {"odds": 0.7, "fail": {"joy": 2, "health": -2}, "fail_out": "You landed in a pond.", "fail_recap": "landed a balloon in a pond"}), _c("Wave from the ground", {"bonds": 2, "joy": 1}, "Somebody has to hold the rope.", "held the rope and was right to")]),
		_e("f_lost", "fun", 0, 3, "Lost Luggage", "This isn't your suitcase. It's full of costumes.", [_c("Wear them", {"joy": 4, "fame": 1}, "You are briefly a duke.", "spent a holiday as a duke"), _c("Track down the owner", {"bonds": 3, "money": 2}, "An opera singer. Front row for life.", "returned a suitcase to an opera singer")]),
		_e("h_dance", "health", 0, 3, "The Dance Class", "Everybody else seems to know the steps.", [_c("Front row", {"health": 3, "joy": 1}, "Wrong, but with conviction.", "danced wrongly in the front row"), _c("Back row", {"health": 2, "bonds": 2}, "All the fun people are here.", "found the fun people in the back row")]),
		_e("h_dent", "health", 0, 3, "The Dentist Remembers", "It has been 'a while'.", [_c("Open wide", {"health": 4, "money": -2}, "A sticker! You earned it.", "faced the dentist and got a sticker"), _c("Reschedule", {"joy": 2, "health": -1}, "Next year. Definitely.", "rescheduled the dentist for the ninth time")]),
		_e("m_attic", "money", 0, 3, "The Box in the Attic", "It says 'Do not open until rich'.", [_c("Open it", {"money": 8}, "Bonds! From a railway that still exists.", "got rich from a box in the attic", {"odds": 0.55, "fail": {"joy": 3}, "fail_out": "A note: 'Told you.'", "fail_recap": "was mocked by a box in the attic"}), _c("Wait", {"money": 2, "joy": 2}, "You sold it unopened.", "sold a mystery without solving it")]),
		_e("m_quiz", "money", 0, 3, "Quiz Night", "The jackpot question is about ducks.", [_c("Trust your gut", {"money": 9}, "It was 'mallard'. It's always 'mallard'.", "won a jackpot with the word 'mallard'", {"odds": 0.5, "fail": {"joy": 2}, "fail_out": "It was 'goose'. An outrage.", "fail_recap": "lost a quiz over a goose"}), _c("Ask your team", {"bonds": 3, "money": 2}, "Gary knows ducks.", "let Gary answer the duck question")]),
		_e("m_coupon", "money", 0, 3, "Coupon Season", "You have a binder. You have a system.", [_c("Clear the shelves", {"money": 6, "joy": -1}, "They owe YOU two dollars.", "made a supermarket pay them"), _c("Stock the food bank", {"bonds": 4}, "Four hundred tins of soup.", "filled a food bank with a coupon binder")])]
