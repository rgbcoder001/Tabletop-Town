extends RefCounted
## Everything a designer would want to edit: careers, goals, neighborhoods, events, votes.
## Effects (fx) use: money (thousands), joy, bonds, health, fame, energy, xp.

const STAGES := ["Early Twenties", "Building Years", "Midlife", "Retirement"]
const STAGE_SHORT := ["20s", "Building", "Midlife", "Retirement"]
const RECAP_OPEN := ["In the early years, {n} ", "While building a life, {n} ", "In midlife, {n} ", "In retirement, {n} "]

const SPACES := {
	"job": {"name": "Job Board", "hint": "Apply for this round's job. Rivals may too.", "color": Color("4f7cff")},
	"work": {"name": "Work Trouble", "hint": "Something happens on the job.", "color": Color("7a5cd6")},
	"people": {"name": "Encounter", "hint": "Someone enters your life.", "color": Color("ff6f7d")},
	"fun": {"name": "Detour", "hint": "A small adventure.", "color": Color("ffae34")},
	"health": {"name": "Body Talk", "hint": "Your body has opinions.", "color": Color("2fb57c")},
	"money": {"name": "Money Matters", "hint": "Bills, windfalls and bad ideas.", "color": Color("c9a227")},
	"partner": {"name": "Joint Venture", "hint": "A deal with another player. Trust optional.", "color": Color("e0559f")},
	"payday": {"name": "Payday", "hint": "Collect your salary every time you pass.", "color": Color("23a36b")},
	"home": {"name": "For Sale", "hint": "A home is on the market.", "color": Color("b0693c")},
	"family": {"name": "Family", "hint": "Somebody small may join you.", "color": Color("ff8fb8")},
	"grad": {"name": "Graduation", "hint": "Everybody stops here.", "color": Color("e0453a")},
	"wedding": {"name": "The Big Question", "hint": "Everybody stops here.", "color": Color("e0453a")},
	"cross": {"name": "Crossroads", "hint": "Everybody stops here.", "color": Color("e0453a")},
	"wow": {"name": "Wow", "hint": "Anything could happen.", "color": Color("8a3ffc")},
	"retire": {"name": "Retirement", "hint": "Journey's end.", "color": Color("e0453a")},
	"later": {"name": "From Your Past", "hint": "", "color": Color("6a5acd")},
	"gate": {"name": "Stage Gate", "hint": "Arrive early: +4 joy, +1 energy.", "color": Color("f7efe0")},
}

## pay = thousands earned per unit of work, before rank. fx = passive effect every round.
const CAREERS := [
	{"id": "baker", "name": "Night-Shift Baker", "pay": 2, "stage": 0, "fx": {"bonds": 1}, "note": "Everyone loves whoever brings bread."},
	{"id": "courier", "name": "Drone Wrangler", "pay": 3, "stage": 0, "fx": {}, "note": "Honest money. Occasional geese."},
	{"id": "magician", "name": "Street Magician", "pay": 1, "stage": 0, "fx": {"fame": 1, "joy": 1}, "note": "The hat is also the payroll department."},
	{"id": "janitor", "name": "Data Janitor", "pay": 4, "stage": 0, "fx": {"joy": -1}, "note": "Somebody has to fix the spreadsheets."},
	{"id": "kelp", "name": "Kelp Farmer", "pay": 2, "stage": 0, "fx": {"health": 1}, "note": "Cold water, strong shoulders."},
	{"id": "rink", "name": "Roller Rink Owner", "pay": 2, "stage": 0, "fx": {"joy": 1}, "note": "The disco ball is a business expense."},
	{"id": "sketch", "name": "Courtroom Sketcher", "pay": 3, "stage": 1, "fx": {"fame": 1}, "note": "Every defendant asks for better hair."},
	{"id": "plumber", "name": "Crisis Plumber", "pay": 5, "stage": 1, "fx": {"health": -1}, "note": "Nobody calls with good news."},
	{"id": "volcano", "name": "Volcano Guide", "pay": 3, "stage": 1, "fx": {"joy": 1, "fame": 1, "health": -1}, "note": "Reviews are mostly 'warm'."},
	{"id": "satellite", "name": "Satellite Mechanic", "pay": 5, "stage": 1, "fx": {"bonds": -1}, "note": "The commute is mostly vertical."},
	{"id": "mayor", "name": "Reluctant Mayor", "pay": 3, "stage": 2, "fx": {"fame": 1, "bonds": 1, "joy": -1}, "note": "You only went to complain about a bench."},
	{"id": "sleep", "name": "Sleep Consultant", "pay": 4, "stage": 2, "fx": {"health": 1}, "note": "You are, professionally, tired."},
]

## Studying: poor for the first stage, then pick from two better careers at a higher rank.
const STUDENT := {"id": "student", "name": "Student", "pay": 1, "stage": 0, "fx": {"money": -2, "joy": -1}, "note": "Broke now. When your 20s end, pick from two better careers and start at rank 2."}

## price = value at the start of Building Years, Midlife, Retirement and at the finish.
## Every game shifts these a little. fx = perk every round.
const HOMES := [
	{"id": "boat", "name": "Leaky Houseboat", "price": [11, 10, 12, 10], "fx": {"joy": 1}, "note": "Rocks you to sleep.", "trend": "holds its value"},
	{"id": "bank", "name": "Former Bank", "price": [16, 20, 25, 31], "fx": {}, "note": "The vault is the pantry.", "trend": "climbs steadily"},
	{"id": "tree", "name": "Grown-Up Treehouse", "price": [10, 9, 10, 8], "fx": {"health": 1}, "note": "The stairs are a ladder.", "trend": "slowly sheds value"},
	{"id": "castle", "name": "Half a Castle", "price": [21, 22, 25, 26], "fx": {"fame": 1}, "note": "The other half is a car park.", "trend": "creeps upward"},
	{"id": "bakery", "name": "Flat Above a Bakery", "price": [12, 13, 14, 14], "fx": {"bonds": 1}, "note": "Everyone drops by at seven.", "trend": "creeps upward"},
	{"id": "silo", "name": "Converted Silo", "price": [13, 15, 17, 18], "fx": {"health": 1}, "note": "No corners, no clutter.", "trend": "creeps upward"},
	{"id": "ghost", "name": "Haunted Bungalow", "price": [7, 13, 8, 19], "fx": {"bonds": 1}, "note": "The ghost is good company.", "trend": "swings wildly"},
	{"id": "wheel", "name": "Retired Ferris Wheel", "price": [12, 9, 18, 14], "fx": {"joy": 1}, "note": "Great views, twice a minute.", "trend": "swings wildly"},
]

## Goals are checked in Game.goal_progress(). Their targets are in targets.gd. {t} {m} {b} {r} are explained in party_cards.gd.
## want = what a bot chases.
const GOALS := [
	{"id": "early", "name": "Out Early", "text": "Spend {r} or less time on work in all of Retirement, and finish worth {m}, home included.", "want": {"money": 1.6, "health": 1.1}},
	{"id": "broke", "name": "Famous but Broke", "text": "Finish with {t} fame and worth no more than {b}, home included.", "want": {"fame": 3.0, "money": -0.4, "joy": 1.2}},
	{"id": "mattress", "name": "Lumpy Mattress", "text": "Finish worth {m} or more, home included.", "want": {"money": 2.0}},
	{"id": "table", "name": "Long Dinner Table", "text": "Finish with {t} bonds or more.", "want": {"bonds": 2.0}},
	{"id": "ox", "name": "Strong as an Ox", "text": "Finish with {t} health or more.", "want": {"health": 2.0}},
	{"id": "laugh", "name": "Last Laugh", "text": "Finish with {t} joy or more.", "want": {"joy": 2.0}},
	{"id": "hats", "name": "Many Hats", "text": "Work at least {t} different careers.", "want": {"job": 6.0}},
	{"id": "loyal", "name": "One True Calling", "text": "Keep your first career all game and reach rank {t}.", "want": {"xp": 1.6, "money": 1.0, "job": -9.0}},
	{"id": "level", "name": "Even Keel", "text": "Finish with joy, bonds and health all at {t} or more.", "want": {"joy": 1.4, "bonds": 1.4, "health": 1.6}},
	{"id": "story", "name": "Good Story", "text": "Land on at least {t} Detour spaces.", "want": {"fun": 7.0, "joy": 1.2}},
]

const HOODS := [
	{"name": "Harbor Row", "type": "people", "fx": {"bonds": 2}, "art": "harbor"},
	{"name": "Copper Heights", "type": "money", "fx": {"money": 3}, "art": "towers"},
	{"name": "Windmill Flats", "type": "health", "fx": {"health": 2}, "art": "windmill"},
	{"name": "Lantern Market", "type": "fun", "fx": {"joy": 2}, "art": "lantern"},
	{"name": "Observatory Hill", "type": "work", "fx": {"xp": 2}, "art": "dome"},
	{"name": "Cactus Junction", "type": "fun", "fx": {"energy": 1}, "art": "cactus"},
	{"name": "Pinecone Pass", "type": "health", "fx": {"joy": 2}, "art": "pines"},
	{"name": "Billboard Mile", "type": "work", "fx": {"fame": 1}, "art": "billboard"},
	{"name": "Orchard Bend", "type": "people", "fx": {"health": 2}, "art": "orchard"},
	{"name": "Lighthouse Point", "type": "partner", "fx": {"bonds": 3}, "art": "lighthouse"},
]

static func _c(label: String, fx: Dictionary, out: String, recap: String, extra := {}) -> Dictionary:
	var d := {"label": label, "fx": fx, "out": out, "recap": recap}
	d.merge(extra)
	return d

static func _e(id: String, type: String, lo: int, hi: int, title: String, text: String, choices: Array) -> Dictionary:
	return {"id": id, "type": type, "lo": lo, "hi": hi, "title": title, "text": text, "choices": choices}

## odds + fail* make a choice a gamble. later/wait schedules a follow-up event.
static func events() -> Array:
	return [
		# --- Work ---
		_e("w_reply", "work", 0, 1, "Reply All", "You sent your honest opinion of the boss to 4,000 people.", [
			_c("Own it", {"fame": 2, "money": -3}, "You are a legend with a warning letter.", "accidentally told 4,000 coworkers the truth"),
			_c("Blame the cat", {"joy": 2}, "The cat has been called in for a meeting.", "let the cat take the fall at work")]),
		_e("w_intern", "work", 0, 2, "The Brilliant Intern", "An intern has quietly fixed your worst problem.", [
			_c("Give them full credit", {"bonds": 3}, "They will remember this.", "gave an intern full credit", {"later": "l_intern", "wait": [2, 5]}),
			_c("Present it yourself", {"money": 6, "bonds": -2}, "Applause. A little too much of it.", "took credit for an intern's idea")]),
		_e("w_rival", "work", 0, 1, "Desk Rival", "Your sworn office rival is crying in the stairwell.", [
			_c("Sit down with them", {"bonds": 2}, "It turns out you both hate the same printer.", "made peace with a sworn rival", {"later": "l_rival", "wait": [2, 5]}),
			_c("Take their parking spot", {"joy": 3}, "Closest you have ever parked.", "stole a rival's parking spot", {"later": "l_spot", "wait": [2, 5]})]),
		_e("w_overtime", "work", 0, 3, "Just One More Thing", "It's 5:58 on Friday and your phone lights up.", [
			_c("Answer it", {"money": 6, "health": -2, "xp": 1}, "One thing became nineteen things.", "worked one weekend too many"),
			_c("Drop phone in soup", {"joy": 3, "money": -2}, "The soup is ruined. You are free.", "silenced a work call with soup")]),
		_e("w_robot", "work", 1, 3, "The Helpful Robot", "The office robot would like to do your job.", [
			_c("Train it", {"money": 7, "xp": -1}, "It sends you a thank-you card. Ominous.", "trained a robot replacement"),
			_c("Befriend it", {"joy": 2, "bonds": 1}, "It now covers for your long lunches.", "befriended the office robot")]),
		_e("w_keynote", "work", 1, 3, "Emergency Keynote", "The speaker is stuck in an elevator. You own a blazer.", [
			_c("Wing it", {"fame": 3, "money": 4}, "Standing ovation. Nobody took notes.", "improvised a keynote to a standing ovation", {"odds": 0.55, "fail": {"fame": 1, "joy": -3}, "fail_out": "You said 'synergy' eleven times.", "fail_recap": "said 'synergy' eleven times on stage"}),
			_c("Rescue the speaker", {"bonds": 3}, "Two hours in a shaft makes a friend.", "rescued a stranger from an elevator")]),
		_e("w_strike", "work", 1, 2, "Break Room Uprising", "Management has replaced the coffee with 'coffee concept'.", [
			_c("Lead the revolt", {"bonds": 3, "fame": 1, "money": -4}, "The beans are back.", "led the great coffee revolt"),
			_c("Sell real coffee", {"money": 5}, "A thriving black market in dark roast.", "ran a black market in dark roast")]),
		_e("w_consult", "work", 2, 3, "Wise Elder of the Office", "Your old company wants to pay you to remember things.", [
			_c("Remember things", {"money": 9, "joy": -1}, "You alone know the password.", "got paid handsomely to remember a password"),
			_c("Teach a class instead", {"bonds": 3, "joy": 1}, "They laugh at the right moments.", "taught a class of eager beginners")]),
		# --- People ---
		_e("p_bench", "people", 0, 1, "The Other Half of the Bench", "A stranger offers you half of a very good sandwich.", [
			_c("Stay and talk", {"bonds": 4}, "You talk until the streetlights come on.", "met someone special over half a sandwich", {"later": "l_wedding", "wait": [2, 4]}),
			_c("Take sandwich, leave", {"joy": 2, "health": 1}, "Truly excellent sandwich.", "valued a sandwich over romance")]),
		_e("p_room", "people", 0, 1, "Five Roommates, One Fridge", "Someone ate your labeled leftovers.", [
			_c("Host a family dinner", {"bonds": 3, "money": -2}, "The thief brought dessert.", "turned four roommates into family"),
			_c("Install a tiny camera", {"joy": 2, "bonds": -1}, "It was you. You sleepwalk.", "investigated a fridge theft and found the culprit in the mirror")]),
		_e("p_pet", "people", 0, 3, "It Followed You Home", "A one-eyed dog has decided you live together.", [
			_c("Name it", {"joy": 3, "bonds": 2, "money": -4}, "His name is Gerald. He is in charge.", "was adopted by a one-eyed dog named Gerald"),
			_c("Find its owner", {"bonds": 2, "money": 2}, "Tears, a reward and a lot of drool.", "reunited a lost dog with its family")]),
		_e("p_loan", "people", 0, 2, "Can I Ask You Something?", "Your oldest friend needs $6k and won't say why.", [
			_c("Hand it over", {"money": -6, "bonds": 4}, "They hug you too long.", "lent a friend money with no questions asked", {"later": "l_loan", "wait": [2, 5]}),
			_c("Offer a couch instead", {"bonds": 1}, "They stay nine weeks.", "hosted a couch guest for nine weeks")]),
		_e("p_kid", "people", 1, 2, "A Very Small Roommate", "There's a chance to become somebody's parent.", [
			_c("Say yes", {"bonds": 6, "joy": 2, "money": -6, "energy": -1}, "Nobody sleeps. Everybody's happy.", "became a parent", {"later": "l_kid", "wait": [2, 4]}),
			_c("Be the fun relative", {"joy": 3, "bonds": 1}, "You arrive with drums and leave by six.", "became the relative who gives drums as gifts")]),
		_e("p_reunion", "people", 2, 3, "Reunion", "Everyone from school is here and nobody can read the name tags.", [
			_c("Exaggerate wildly", {"fame": 2, "joy": 1}, "You are now, apparently, an astronaut.", "convinced a whole reunion about being an astronaut"),
			_c("Apologize to someone", {"bonds": 4}, "Thirty years lighter.", "made an apology thirty years late")]),
		_e("p_neighbor", "people", 1, 3, "The Hedge Dispute", "Your neighbor trimmed your hedge into a rude shape.", [
			_c("Trim theirs back", {"joy": 3, "bonds": -1, "fame": 1}, "Tour buses now slow down.", "won a topiary war"),
			_c("Bring over a pie", {"bonds": 3}, "Peace, with crust.", "ended a hedge war with pie")]),
		_e("p_choir", "people", 2, 3, "The Tuesday Choir", "They need a tenor, or anyone with a working throat.", [
			_c("Join", {"bonds": 4, "joy": 1}, "You are loud and welcome.", "found a second family in a Tuesday choir"),
			_c("Manage them", {"money": 4, "fame": 1}, "They play three supermarkets.", "took a small choir on a supermarket tour")]),
		# --- Detours ---
		_e("f_train", "fun", 0, 1, "Wrong Train", "This is not your train. It's heading for the coast.", [
			_c("Stay on it", {"joy": 5, "money": -3}, "Best wrong decision so far.", "took the wrong train and stayed on it"),
			_c("Get off and walk", {"health": 2}, "Eleven miles. Good calves.", "walked eleven miles home from the wrong station")]),
		_e("f_band", "fun", 0, 2, "Garage Band", "Three friends, two amps, no drummer, one name nobody likes.", [
			_c("Go on tour", {"fame": 3, "joy": 3, "money": -5}, "You are huge in one specific town.", "toured with a band that was huge in one town", {"later": "l_band", "wait": [3, 6]}),
			_c("Play the wedding", {"money": 4, "bonds": 1}, "They only wanted slow songs.", "played one very slow wedding")]),
		_e("f_boat", "fun", 1, 3, "Boat for Sale: Cheap", "The ad says 'floats, mostly'.", [
			_c("Buy it", {"joy": 7, "money": -5}, "She's called Probably. You love her.", "bought a boat called Probably", {"odds": 0.65, "fail": {"joy": 1, "money": -6}, "fail_out": "It now floats never.", "fail_recap": "owned a boat for about eleven minutes"}),
			_c("Befriend a boat owner", {"bonds": 2, "joy": 2}, "All of the sea, none of the bills.", "befriended someone with a boat, wisely")]),
		_e("f_bake", "fun", 0, 3, "Giant Vegetable Contest", "Your pumpkin has its own weather.", [
			_c("Enter it", {"fame": 2, "joy": 2}, "Second place. The winner was suspicious.", "grew a pumpkin of regional importance"),
			_c("Soup for the street", {"bonds": 2, "health": 1}, "It took nine days to finish.", "fed an entire street from one pumpkin")]),
		_e("f_karaoke", "fun", 0, 3, "The Microphone Is Free", "The room goes quiet and looks at you.", [
			_c("Full power ballad", {"joy": 3, "fame": 2}, "There was a key change. You survived it.", "conquered a karaoke bar", {"odds": 0.6, "fail": {"joy": -1, "fame": 2}, "fail_out": "It has been viewed two million times.", "fail_recap": "went viral for a truly terrible high note"}),
			_c("Push a friend up", {"bonds": 3}, "They were astonishing.", "launched a friend's singing career")]),
		_e("f_van", "fun", 1, 2, "The Van Idea", "What if you sold most of it and lived in a van?", [
			_c("Three months, max", {"joy": 6, "bonds": -1, "money": -3}, "You can now cook anything on one burner.", "lived in a van for a while"),
			_c("Rent it to others", {"money": 5}, "They leave sand in everything.", "rented a van to dreamers")]),
		_e("f_dance", "fun", 2, 3, "Beginner's Tango", "Your partner is ninety and leads like a tugboat.", [
			_c("Keep up", {"joy": 3, "health": 2}, "You sleep like a stone.", "learned tango from a ninety-year-old"),
			_c("Enter the contest", {"fame": 3, "joy": 1, "health": -1}, "A rose, a trophy, a hip complaint.", "won a tango trophy and a hip complaint")]),
		_e("f_book", "fun", 2, 3, "The Novel in the Drawer", "Chapter one has been excellent for twenty years.", [
			_c("Finish it", {"fame": 3, "joy": 3, "health": -1}, "Eleven strangers write to say thank you.", "finally finished the novel in the drawer"),
			_c("Read it to friends", {"bonds": 3, "joy": 1}, "They demand a chapter two.", "read an unfinished novel aloud to friends")]),
		# --- Health ---
		_e("h_cough", "health", 0, 2, "That Cough", "It's been three weeks. It has a rhythm now.", [
			_c("See someone", {"health": 4, "money": -3}, "Caught early. Gold star.", "actually went to the doctor"),
			_c("Walk it off", {"joy": 1}, "Look at that. Gone.", "defeated a cough by ignoring it", {"odds": 0.45, "fail": {"health": -5}, "fail_out": "It was not nothing.", "fail_recap": "tried to walk off something serious"})]),
		_e("h_race", "health", 0, 2, "Accidental Half Marathon", "You joined a crowd looking for free bananas.", [
			_c("Finish the race", {"health": 3, "fame": 1, "joy": -1}, "You have a medal and no toenails.", "accidentally ran a half marathon"),
			_c("Just the bananas", {"health": 1, "joy": 2}, "Potassium achieved.", "infiltrated a race for the bananas")]),
		_e("h_sleep", "health", 0, 3, "3:12 a.m.", "The ceiling again. You know it well.", [
			_c("Fix your sleep", {"health": 3, "energy": 1, "joy": -1}, "Bed at ten. You are a new animal.", "learned to go to bed at ten"),
			_c("Use the hours", {"money": 6, "health": -2}, "Productive. Slightly translucent.", "ran a business entirely at 3 a.m.")]),
		_e("h_cold", "health", 1, 3, "The Cold Water People", "They swim in the lake in January and won't stop smiling.", [
			_c("Jump in", {"health": 3, "bonds": 2}, "You scream. Then you smile. Oh no.", "joined the cold water people"),
			_c("Sell them cocoa", {"money": 5}, "Best corner in town.", "made good money selling cocoa to swimmers")]),
		_e("h_back", "health", 1, 3, "You Bent Down Wrong", "A sock. It was a sock.", [
			_c("Do the exercises", {"health": 3, "joy": -1}, "You own a foam roller and opinions.", "was defeated by a sock and trained for the rematch"),
			_c("Buy a miracle chair", {"money": -5, "joy": 3, "health": 1}, "It hums. You hum back.", "bought a chair that hums")]),
		_e("h_check", "health", 2, 2, "The Checkup", "The doctor is looking at your chart and making a noise.", [
			_c("Change everything", {"health": 6, "joy": -2}, "Lentils. So many lentils.", "changed everything after one doctor's noise"),
			_c("Change doctors", {"joy": 2, "health": -3}, "This one likes your jokes.", "kept changing doctors until one liked the jokes")]),
		_e("h_garden", "health", 2, 3, "Dirt Under the Nails", "The garden is winning.", [
			_c("Fight back daily", {"health": 3, "joy": 2}, "Tomatoes like fists.", "won a long war against a garden"),
			_c("Rent it to bees", {"money": 4, "joy": 1}, "Forty thousand quiet tenants.", "became landlord to forty thousand bees")]),
		# --- Money ---
		_e("m_coin", "money", 0, 2, "Your Cousin's Hot Tip", "It's a coin. It has a frog on it. It cannot fail.", [
			_c("Put in $5k", {"money": 12}, "You sold ten minutes before the crash.", "got rich, briefly, on a frog coin", {"odds": 0.45, "fail": {"money": -5}, "fail_out": "The frog has croaked.", "fail_recap": "lost it all on a frog coin"}),
			_c("Teach cousin budgeting", {"bonds": 2, "money": 1}, "There was a chart. There was crying.", "taught a cousin what a budget is")]),
		_e("m_couch", "money", 0, 1, "Curb Couch", "Free couch. Suspiciously lumpy.", [
			_c("Cut it open", {"money": 7}, "Rolled bills and a 1974 bus pass.", "found a fortune inside a curb couch", {"odds": 0.6, "fail": {"health": -2, "joy": 1}, "fail_out": "Raccoon. Extremely awake.", "fail_recap": "lost a fight with a couch raccoon"}),
			_c("Fix it and sell it", {"money": 3, "xp": 1}, "Vintage, if anyone asks.", "sold a curb couch as vintage")]),
		_e("m_roof", "money", 1, 3, "Drip", "The roof has developed a personality.", [
			_c("Hire a pro", {"money": -5, "energy": 1}, "Silence. Beautiful, dry silence.", "paid real money for a dry ceiling"),
			_c("Do it with friends", {"bonds": 3, "health": -1}, "It leaks somewhere more charming.", "patched a roof with friends and far too much tar")]),
		_e("m_painting", "money", 1, 3, "The Ugly Painting", "An expert turns pale at your yard sale.", [
			_c("Sell it", {"money": 10}, "It was the frame they wanted.", "sold the ugliest painting in town for a fortune"),
			_c("Give it to a museum", {"fame": 3, "joy": 1}, "Your name is on a very small plaque.", "donated a masterpiece that everyone agreed was ugly")]),
		_e("m_tax", "money", 0, 3, "A Letter From the Tax Office", "It's thick.", [
			_c("Pay quietly", {"money": -4, "joy": 1}, "It's over. You can breathe.", "paid the taxes without a fuss"),
			_c("Fight it", {"money": 6}, "They owed you.", "beat the tax office", {"odds": 0.5, "fail": {"money": -8}, "fail_out": "They brought a bigger folder.", "fail_recap": "lost to the tax office's bigger folder"})]),
		_e("m_land", "money", 1, 2, "Eleven Acres of Swamp", "Your great-aunt left you a swamp. She said you'd know why.", [
			_c("Keep it", {"joy": 2}, "The frogs hold concerts.", "inherited a swamp and kept it", {"later": "l_swamp", "wait": [2, 5]}),
			_c("Sell it now", {"money": 6}, "The buyer smiled too much.", "sold an inherited swamp to a smiling stranger")]),
		_e("m_diner", "money", 2, 3, "The Old Diner", "It's closing. It's where everyone goes.", [
			_c("Buy it", {"money": -7, "bonds": 5, "joy": 2}, "You are terrible at eggs. They come anyway.", "saved the old diner"),
			_c("Buy the sign", {"money": 4}, "Collectors go wild for neon.", "sold the old diner's neon sign to a collector")]),
		# --- Follow-ups (drawn only when scheduled) ---
		_e("l_intern", "later", 0, 3, "Remember Me?", "That intern now runs the company, and remembers who was kind.", [
			_c("Take the bonus", {"money": 10}, "It has a comma in it.", "was repaid tenfold by a former intern"),
			_c("Ask for a statue", {"fame": 3, "joy": 2}, "It's life-sized. It's in the lobby.", "got a statue in a corporate lobby")]),
		_e("l_rival", "later", 0, 3, "A Rival's Offer", "Your old rival has money, a startup idea and faith in you.", [
			_c("Start up together", {"money": 14}, "You sell it before anyone asks what it does.", "founded a company with an old rival", {"odds": 0.7, "fail": {"joy": 3, "bonds": 2}, "fail_out": "It sank. You laughed all the way down.", "fail_recap": "sank a startup with an old rival, laughing"}),
			_c("Just get dinner", {"bonds": 4, "joy": 1}, "You raise a glass to the printer.", "had a standing dinner with a former enemy")]),
		_e("l_spot", "later", 0, 3, "The Parking Spot Returns", "Your new landlord looks familiar. You once took their parking spot.", [
			_c("Apologize", {"bonds": 2, "money": -3}, "Accepted. Rent is still up.", "apologized for a very old parking crime"),
			_c("Move out in style", {"joy": 2, "money": -4}, "You left the taps dripping.", "moved out over a parking spot")]),
		_e("l_wedding", "later", 0, 3, "Half a Sandwich, Revisited", "The person from the bench has a question and a ring-shaped box.", [
			_c("Yes!", {"bonds": 6, "joy": 3, "money": -5}, "The cake was a sandwich.", "married the stranger from the bench"),
			_c("Stay best friends", {"bonds": 4, "joy": 1}, "Same bench, every Sunday.", "kept a Sunday bench date for decades")]),
		_e("l_loan", "later", 0, 3, "The Envelope", "That friend you lent money to has slid an envelope under your door.", [
			_c("Accept it", {"money": 13}, "Paid back double. The secret was a bakery.", "had an old loan repaid double"),
			_c("Tear it up", {"bonds": 5, "joy": 2}, "You eat free for life.", "forgave a debt and ate free for life")]),
		_e("l_kid", "later", 0, 3, "They Grew Up", "Your kid wants to study puppetry abroad.", [
			_c("Pay for it", {"money": -7, "bonds": 6, "joy": 2}, "The puppet looks like you.", "raised a celebrated puppeteer"),
			_c("Suggest accounting", {"money": 3, "bonds": -1}, "They do the books for a circus.", "raised the circus's best accountant")]),
		_e("l_band", "later", 0, 3, "The Comeback Tour", "That one specific town wants the band back.", [
			_c("One more time", {"fame": 4, "money": 6, "health": -2}, "Your knees sang backup.", "reunited the band for one last tour"),
			_c("Sell the rights", {"money": 9}, "It's in an ad for gravel now.", "sold a beloved song to a gravel company")]),
		_e("l_swamp", "later", 0, 3, "The Swamp Speaks", "Scientists found a rare singing newt on your land.", [
			_c("Make it a sanctuary", {"fame": 3, "joy": 3}, "They named the newt after you.", "had a singing newt named in their honor"),
			_c("Charge admission", {"money": 11}, "Two shows daily.", "made a fortune from a singing newt")]),
		_e("l_bill", "later", 0, 3, "The Bill Comes Due", "You skipped looking after yourself in your 20s. Your body kept the receipts.", [
			_c("Pay it properly", {"money": -6, "health": 1}, "Slow, dull, effective.", "paid in full for a reckless youth"),
			_c("Limp onward", {"health": -5}, "You make a noise when you sit now.", "limped onward after a reckless youth")]),
	]

## Both players pick In or Out at the same time.
static func ventures() -> Array:
	return [
		{"title": "Food Truck, Shared", "text": "One truck, two bosses, zero permits.", "both": {"money": 9, "bonds": 2}, "alone": {"money": -4}, "out": {"joy": 1}, "recap": "ran a food truck with {o}"},
		{"title": "The Heist (Legal)", "text": "A radio contest needs a team of two and a chicken suit.", "both": {"fame": 2, "joy": 5}, "alone": {"joy": -2, "fame": 2}, "out": {"money": 2}, "recap": "won a radio contest in a chicken suit with {o}"},
		{"title": "Adjoining Allotments", "text": "Tear down the fence and grow twice as much?", "both": {"health": 4, "bonds": 3}, "alone": {"health": -1, "joy": -1}, "out": {"money": 2}, "recap": "tore down a garden fence with {o}"},
		{"title": "The Escape Room", "text": "You could buy it. Neither of you has ever escaped one.", "both": {"money": 7, "joy": 3}, "alone": {"money": -5}, "out": {"joy": 1}, "recap": "bought an escape room with {o} and got locked in"},
		{"title": "Matching Tattoos", "text": "It's 2 a.m. and the shop is open.", "both": {"bonds": 6, "health": -1}, "alone": {"fame": 1, "joy": -2}, "out": {"health": 1}, "recap": "got matching tattoos with {o}"},
		{"title": "Tandem Bicycle", "text": "Somebody has to sit at the back. You both know who.", "both": {"health": 3, "joy": 4}, "alone": {"health": 1, "joy": -2}, "out": {"money": 1}, "recap": "crossed a mountain range on a tandem with {o}"},
		{"title": "Buy the Racehorse", "text": "His name is Maybe. He's looking at you both.", "both": {"money": 8, "fame": 2}, "alone": {"money": -5, "joy": 1}, "out": {"joy": 1}, "recap": "owned a racehorse called Maybe with {o}"},
		{"title": "The Podcast", "text": "Two people. Two microphones. Nothing to say.", "both": {"fame": 4, "money": 3}, "alone": {"fame": 1, "joy": -2}, "out": {"joy": 1}, "recap": "hosted a baffling podcast with {o}"},
	]

## {n} is the person whose fate is being decided.
static func votes() -> Array:
	return [
		{"title": "The Shed", "text": "{n} has been hammering in the shed for weeks. What's in there?", "a": ["A flying machine", {"fame": 3, "health": -2}, "unveiled a flying machine that almost flew"], "b": ["A secret sauna", {"health": 3, "joy": 1}, "built a secret sauna in the shed"]},
		{"title": "Town Festival", "text": "The festival needs somebody. The town looks at {n}.", "a": ["Crown them", {"fame": 3, "money": -3}, "was crowned at the town festival"], "b": ["Dunk tank", {"bonds": 4, "joy": -1}, "spent a whole festival in the dunk tank"]},
		{"title": "The Mystery Parcel", "text": "A parcel arrives for {n}. It ticks.", "a": ["It's an heirloom clock", {"money": 7}, "inherited an extremely loud clock"], "b": ["It's a baby tortoise", {"joy": 4, "bonds": 1}, "received a tortoise in the mail"]},
		{"title": "Street Naming", "text": "The council has one spare street and {n} has a name.", "a": ["Name the big one", {"fame": 4}, "had a main road named after them"], "b": ["Name the cul-de-sac", {"bonds": 4}, "had a tiny, beloved cul-de-sac named after them"]},
		{"title": "The Haircut", "text": "{n} fell asleep in the barber's chair. The barber awaits instructions.", "a": ["Something bold", {"fame": 2, "joy": 2}, "wore the boldest haircut in the county"], "b": ["Shave it all", {"health": 1, "money": 5}, "saved a fortune on shampoo"]},
		{"title": "Long Weekend", "text": "Everyone chips in to send {n} away. Where to?", "a": ["Silent retreat", {"health": 4, "joy": -1}, "lasted four days at a silent retreat"], "b": ["Clown college", {"joy": 4, "money": -2}, "graduated from clown college"]},
		{"title": "The Statue Problem", "text": "Somebody sat on the founder's statue, and {n} was nearby.", "a": ["They did it", {"fame": 3, "money": -4}, "was blamed for breaking the founder's statue"], "b": ["They saved it", {"bonds": 3, "fame": 1}, "caught a falling statue"]},
		{"title": "Community Play", "text": "The play needs {n}. Which part?", "a": ["The villain", {"fame": 2, "joy": 2}, "stole the show as a villain"], "b": ["Back half of the horse", {"bonds": 3, "joy": 1}, "gave a moving performance as half a horse"]},
	]
