#define SAYTIME 2 SECONDS

#define FORTUNE_API(ckey)
#ifdef TESTING
	#define FORTUNE_API(ckey) "http://127.0.0.1:1251/?ckey=[ckey]"
#endif

/// Indicates use of profanity
#define SCRUB_TRAIT_PROFANE "Profane"
/// Indicates use of words like "thanks", "please", and "sorry"
#define SCRUB_TRAIT_WARM "Warm"
/// Indicates use of words like "yea", "yo", "nope", and "nah"
#define SCRUB_TRAIT_SLANGY "Slangy"
/// Indicates use of words like "perhaps", "suppose", and "apparently"
#define SCRUB_TRAIT_POMPOUS "Pompous"
/// Indicates use of words like "blood", "death", and "shot"
#define SCRUB_TRAIT_BLOODTHIRSTY "Bloodthirsty"
/// Indicates use of words like "law", "crime", "warden", and "brig"
#define SCRUB_TRAIT_LAWFUL "Lawful"
/// Indicates use of words like "aww", "ooh", and "wow"
#define SCRUB_TRAIT_EXCITABLE "Excitable"
/// Indicates use of words like "aye", "aint", "ya", and "lad"
#define SCRUB_TRAIT_DIALECT "Dialect"
/// Indicates use of words like "um", "probably", "huh", and "think"
#define SCRUB_TRAIT_UNCERTAIN "Uncertain"
/// Indicates use of words like "evil", "steal", "ling", and "heretic"
#define SCRUB_TRAIT_PARANOID "Paranoid"

/datum/config_entry/number/fortune_http_timeout_seconds
	default = 45
	min_val = 0

/obj/machinery/fortune_teller
	name = "fortune teller"
	icon = 'icons/obj/machines/computer.dmi'
	icon_state = "slots"
	density = TRUE
	var/telling_fortune = FALSE
	/// List of "remedy" items for people with two of the same element in their stems (imbalanced)
	/// Based on the chinese five element destructive cycle (wood -> earth -> water -> fire -> metal -> wood)
	/// EG the "earth" key should have "wood" items since wood is destructive to earth
	var/static/alist/remedy_trinkets = alist(
		wood = list(/obj/item/papercutter, /obj/item/coin/silver),
		fire = list(/obj/item/reagent_containers/spray),
		earth = list(/obj/item/clipboard),
		metal = list(/obj/item/lighter),
		water = list(/obj/item/stack/ore/slag),
	)
	/// All ten Scrubbier personaility traits.
	var/static/list/traits = list(
		SCRUB_TRAIT_PROFANE, SCRUB_TRAIT_WARM, SCRUB_TRAIT_SLANGY, SCRUB_TRAIT_POMPOUS,
		SCRUB_TRAIT_BLOODTHIRSTY, SCRUB_TRAIT_LAWFUL, SCRUB_TRAIT_EXCITABLE,
		SCRUB_TRAIT_DIALECT, SCRUB_TRAIT_UNCERTAIN, SCRUB_TRAIT_PARANOID
	)


/obj/machinery/fortune_teller/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_BYPASS_MEASURES, INNATE_TRAIT)

/obj/machinery/fortune_teller/item_interaction(mob/living/user, obj/item/inserted, list/modifiers)
	if(istype(inserted, /obj/item/coin))
		if(telling_fortune)
			balloon_alert(user, "busy!")
			to_chat(
				user,
				span_warning("\The [src] rejects [inserted], it's already busy telling a fortune!"),
				type = MESSAGE_TYPE_INFO
			)
			return ITEM_INTERACT_BLOCKING
		var/obj/item/coin/inserted_coin = inserted
		if(!user.temporarilyRemoveItemFromInventory(inserted_coin))
			return ITEM_INTERACT_BLOCKING
		balloon_alert(user, "coin inserted")
		qdel(inserted_coin)

		tell_fortune(user.client)
		return ITEM_INTERACT_BLOCKING
	return NONE

/**
 * !! PLEASE FOR THE LOVE OF GOD DO NOT PORT THIS WITHOUT EXPLICIT PERMISSION !!
 * PapaMichael has given the go-ahead to use scrubbier for this event.
 * This endpoint is expensive, and this event is using fortune machines
 * in a controlled and limited environment!
 */
/obj/machinery/fortune_teller/proc/tell_fortune(client/target)
	set waitfor = FALSE
	telling_fortune = TRUE
	var/datum/http_request/req = new
	var/static/list/headers = list(
		Accept = "application/json",
		Connection = "close"
	)

	req.prepare("GET", FORTUNE_API(target.ckey), timeout_seconds = CONFIG_GET(number/fortune_http_timeout_seconds))
	req.begin_async()

	var/greet = pick("Ah, hello. ", "Hello there. ", "Hello.", "My my.", prob(50); "")
	var/is_green = FALSE
	if (target.player_age > 4 YEARS)
		speak("[greet]I recognize you... You contain an extraordinarily old soul.")
		speak("How marvelous.")
	else if (target.player_age > 2 YEARS)
		speak("[greet]Welcome... I already know what you came here for.")
	else
		is_green = TRUE
		speak("My, you must be new. Welcome.")
	speak("Let's see what the future has in store for you.")
	speak("But first, I must peer into your soul and detemine who you are.")
	if (is_green)
		speak("Please keep in mind less matured souls are harder to read.")
	var/accum = SAYTIME
	while(!req.is_complete())
		if(accum >= 3 SECONDS) // say shit every 3 seconds
			speak(pick("Hmmm...", "... I see ...", "Ah..."), time = 0 SECONDS)
			accum = 0
		sleep(1 SECONDS)
		accum += 1 SECONDS

	var/datum/http_response/response = req.into_response()
	if(response.errored)
		message_admins("Fortune machine failed to connect to scrubbier, if persistent consider disabling")
		testing("Fortune connection fail: [response.error]")
		speak("...How unfortunate, my abilities are inhibited at the moment.", time = SAYTIME * 0.8)
		speak("Please try again later.")
		telling_fortune = FALSE
		return
	var/data = json_decode(response.body, JSON_STRICT)
	ASSERT(data)
	// Scrubbier can't/won't find shit, cry
	if(data["state"] == "none")
		speak("Hmmm, you're quite the enigma. Your soul is secluded.")
		speak("...I'm sorry, I'm unable to tell your fortune.") // TODO: Maybe just skip the scrubbier portion?
		telling_fortune = FALSE
		return
	// Scrubbier says there's not a lot of info to go off
	if(data["thin"] == TRUE)
		speak("[is_green?"...As predicted. ":""]Your soul has yet to fully blossom.", time = SAYTIME * 0.9)
		speak("I will continue, but my results may differ from your self image.")

	// TODO: Actually do fortune results
	format_text()
	speak_desc_from_trait(data["trait"], TRUE)
	speak_desc_from_trait(data["runnerUp"], TRUE)

	speak("... That is all. Here is your complimentary goodie bag.")

	//var/bag = new /obj/item/storage/fortune_goodie_bag(get_turf(src))
	var/obj/item/paper/printed_paper = new /obj/item/paper(get_turf(src))
	printed_paper.name = "paper - fortune"
	printed_paper.add_raw_text("<code>[response.status_code]</code>")
	printed_paper.add_raw_text("<hr><p><code>[replacetext(response.body, "\n", "<br>")]</code></p>")
	printed_paper.update_appearance()
	telling_fortune = FALSE

/obj/machinery/fortune_teller/proc/fortune()
	. = ""
	. += "<center><h2>[command_name()], TCD [time2text(world.realtime, "DDD, MMM DD")], [CURRENT_STATION_YEAR]</h2></center><hr>"
	. += "Thank you for participating in Nanotrasen's fortune telling program.\
	<hr><h2>Your Heavenly Stems</h2>\
	The heavenly stems represent core traits of a person. There are ten in total, a pair for each of the five elements \
	(wood, fire, earth, metal, and water). \
	I have identified the two stems I think represent you the best:"

	. += "<h3>Ocean - Ren</h3>"
	. += "People of the ocean stem are bold and ambitious, yet can be unfocused and restless. \
	Those of the ocean may be considered crass or profane."

	. += "<h3>Mountain - Wu</h3>"
	. += "People of the mountain stem are known to be reliable and authouritative, but are often overbearing or rigid.\
	Your strong sense of justice is an anchor amongst your peers."

	. += "<hr><h2>Next Year's Forecast</h2>\
	This is what I see in your future for the year of the goat. \
	You would be wise to heed this carefully.<br>"
	. += "You are at a pivotal point in your life. The decisions you make this year will either lead you to greatness\
	or doom you to irrelevance. Tread carefully."

	. += "<hr><h2>Final Notes</h2>\
	<ul>"
	. += "<li>Your lucky trinket is a magic eight ball.</li>"
	. += "<li>Catastrophe strikes often after you say \"dummy\".</li>"
	. += "<li>Avoid the number 12.</li>"
	. += "</ul>"

/obj/machinery/fortune_teller/proc/speak(message, time = SAYTIME)
	/*if(!is_operational)
		return*/
	if(!message)
		return
	say(message, ignore_spam = TRUE, filterproof = TRUE)
	sleep(time)

/obj/machinery/fortune_teller/proc/speak_desc_from_trait(trait, also)
	switch(trait)
		if(SCRUB_TRAIT_PROFANE)
			speak("You're [also?"also":""] quite foul mouthed, aren't you?")
		if(SCRUB_TRAIT_WARM)
			speak("You're [also?"also":""] an empathetic person")
		if(SCRUB_TRAIT_SLANGY)
			speak("[also?"you're also":""] not one to conform to the rules, are you?")
		if(SCRUB_TRAIT_POMPOUS)
			speak("You're quite verbose.")
		if(SCRUB_TRAIT_BLOODTHIRSTY)
			speak("You speak of mortality often.")
		if(SCRUB_TRAIT_LAWFUL)
			speak("You speak of law often.")
		if(SCRUB_TRAIT_EXCITABLE)
			speak("You speak of excitement often.")
		if(SCRUB_TRAIT_DIALECT)
			speak("You speak of dialectoften.")
		if(SCRUB_TRAIT_UNCERTAIN)
			speak("You speak of mortality often.")
		if(SCRUB_TRAIT_PARANOID)
			speak("You speak of mortality often.")
		else
			ASSERT(FALSE)

/obj/item/storage/fortune_goodie_bag
	name = "goodie bag"
	desc = "A bag of goodies."
	icon = 'icons/obj/toys/dice.dmi'
	icon_state = "dicebag"
	w_class = WEIGHT_CLASS_SMALL

#undef SAYTIME
#undef FORTUNE_API
#undef SCRUB_TRAIT_PROFANE
#undef SCRUB_TRAIT_WARM
#undef SCRUB_TRAIT_SLANGY
#undef SCRUB_TRAIT_POMPOUS
#undef SCRUB_TRAIT_BLOODTHIRSTY
#undef SCRUB_TRAIT_LAWFUL
#undef SCRUB_TRAIT_EXCITABLE
#undef SCRUB_TRAIT_DIALECT
#undef SCRUB_TRAIT_UNCERTAIN
#undef SCRUB_TRAIT_PARANOID
