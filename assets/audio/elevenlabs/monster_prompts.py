"""Prompts for the seven monsters. Running this adds them to catalog.json and prints the lists for the ElevenLabs flow."""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
EVENTS = {"Roar": 2.6, "Death": 2.6, "Idle": 2.6, "Body": 2.6,
          "Attack": 1.6, "Charge": 1.6, "Spit": 1.6, "Hurt": 1.6, "Strike": 1.6, "Step": 1.0}
END = ", loud, rich and full-bodied, close microphone, no music"
# Body is only a mixing layer: the chest and machinery under every voice
PROMPTS = {
    "StalkerHound": {
        "Roar": "Robot attack dog roaring, snarling wolf growl mixed with a distorted steel throat and whining servos, vicious",
        "Death": "Robot attack dog dying, yelping snarl that glitches and slows down, servos grinding to a stop, body clattering down",
        "Idle": "Robot attack dog idling, low threatening wolf growl with clicking servos and short breaths through a metal muzzle",
        "Body": "Dense robotic machinery growl, electric motors, gears and a low animal snarl running together without pause",
        "Attack": "Robot attack dog lunging, explosive snarling bark with a fast servo whine",
        "Charge": "Robot attack dog sprinting in, snarling faster and faster with revving electric motors",
        "Spit": "Robot attack dog building up acid in its throat, gargling growl with pressure pump and electric buzz, then a burst",
        "Hurt": "Robot attack dog hit hard, sharp angry yelp with metal crunch and electric sparks",
        "Strike": "Steel jaws biting through meat and metal, violent crunch with a snarl and servo snap",
        "Step": "One robot dog paw step on concrete, solid metal tap with claw scratch and servo click",
    },
    "NocturnalAlphaHound": {
        "Roar": "Giant alpha wolf machine howling, deep howl turning into a brutal double-voiced metallic roar, terrifying",
        "Death": "Giant alpha wolf machine dying, long broken howl falling in pitch, power core failing, heavy metal body collapsing",
        "Idle": "Giant wolf machine prowling at night, very deep slow growl with heavy breathing and humming power core",
        "Body": "Huge wolf chest growl layered with a deep humming power core and heavy motors, continuous and dense",
        "Attack": "Giant wolf machine pouncing, deep ferocious double-voiced bark with heavy jaw motors",
        "Charge": "Giant wolf machine charging, deep growl rising into a roar with heavy galloping motors",
        "Spit": "Giant wolf machine heaving up acid, deep wet retching growl with a rising power core, then a heavy burst",
        "Hurt": "Giant wolf machine wounded, deep furious roar with armor cracking and sparks",
        "Strike": "Giant wolf jaws crushing armor and bone, massive bite crunch with a deep growl",
        "Step": "One giant wolf machine paw step on concrete, heavy padded thud with steel claws and motor hum",
    },
    "RukoLurker": {
        "Roar": "Blind cave creature shrieking, fast throat clicks exploding into a piercing raspy scream with wet rattling throat",
        "Death": "Blind cave creature dying, choking scream breaking into slowing throat clicks, wet gurgle and bones cracking",
        "Idle": "Blind cave creature listening in the dark, fast echolocation clicks, wet throat rattle and creepy raspy breathing",
        "Body": "Wet croaking throat rattle, thick fleshy vocal sac vibrating fast and continuously, creepy and dense",
        "Attack": "Blind cave creature attacking, sudden raspy screech with rattling throat clicks",
        "Charge": "Blind cave creature rushing in, clicks getting faster and faster into a harsh scream",
        "Spit": "Blind cave creature swelling its throat sac, stretching wet croak with bubbling bile, then a sharp spray",
        "Hurt": "Blind cave creature hit, short pained raspy shriek with wet flesh and a bone crack",
        "Strike": "Long bony claws slashing flesh, three fast wet rips with cracking bone and a hiss",
        "Step": "One bony clawed hand slapping on concrete, flesh pat with clicking claws",
    },
    "ArmoredBehemoth": {
        "Roar": "Colossal armored bull beast roaring, deep bison bellow with a diesel engine growl and shaking steel plates, enormous",
        "Death": "Colossal armored bull beast dying, long agonized bellow, engine stalling, tons of armor crashing to the ground",
        "Idle": "Colossal armored bull beast breathing, huge snorts through the nose, low rumbling chest and creaking armor plates",
        "Body": "Massive diesel engine rumble mixed with a deep bull growl and rattling steel plates, continuous and dense",
        "Attack": "Colossal armored bull beast swinging, short furious bellow with grinding steel and a hydraulic blast",
        "Charge": "Colossal armored bull beast charging, hoof scraping concrete, furious snort, engine revving up into a bellow",
        "Spit": "Colossal armored beast pumping acid, deep belly gurgle with rising steam pressure, then a violent burst",
        "Hurt": "Colossal armored bull beast hit, angry deep grunt with dented steel and a steam leak",
        "Strike": "Steel horns smashing into a concrete wall, crunching impact, rebar bending, rubble spraying, heavy snort",
        "Step": "One colossal hoof step, crunching concrete and grit under tons of weight, armor plates clanking",
    },
    "CiliwungCrawler": {
        "Roar": "Giant swamp crocodile monster roaring, deep wet guttural bellow with bubbling water and long harsh hiss",
        "Death": "Giant swamp reptile dying, wet gurgling roar drowning in slime, last bubbling breath, soggy body slapping down",
        "Idle": "Giant swamp reptile lurking, slow wet breathing through gills, bubbling throat, deep croaks and dripping slime",
        "Body": "Thick bubbling swamp mud mixed with a deep crocodile growl and wet gurgling throat, continuous and dense",
        "Attack": "Giant swamp reptile lunging, sudden wet guttural snarl with a loud hiss and splashing",
        "Charge": "Giant swamp reptile rushing, splashing and slithering fast with a rising guttural growl",
        "Spit": "Giant swamp reptile vomiting bile, deep slimy gurgle rising from the belly, then a thick wet splatter",
        "Hurt": "Giant swamp reptile hit, wet pained croaking bark with cracked shell and slime squelch",
        "Strike": "Crocodile jaws slamming shut on flesh, massive wet chomp with bone crunch and slime",
        "Step": "One heavy webbed wet foot slapping into mud and water, squelch and drip",
    },
    "WendigoWalker": {
        "Roar": "Wendigo screaming, elk bugle twisted into a hoarse human scream with a deep demonic growl under it, horrifying",
        "Death": "Wendigo dying, hoarse human-like wail breaking into a rattling last breath, antlers and bones snapping, body falling",
        "Idle": "Wendigo breathing in the dark, hoarse starving human breaths, creaking antlers, low moan and clicking bones",
        "Body": "Deep demonic throat growl with hoarse breath and creaking dry bones, continuous and dense",
        "Attack": "Wendigo attacking, hoarse furious human-like shriek with a deep growl and bones cracking",
        "Charge": "Wendigo running at you, hoarse panting getting faster into a rising scream with cracking joints",
        "Spit": "Wendigo retching black bile, choking human-like gag with a deep growl, then a wet splash",
        "Hurt": "Wendigo hit, hoarse pained human-like cry with cracking bone and a growl",
        "Strike": "Huge bone claws tearing a body open, heavy swing, bone crack and deep wet rip",
        "Step": "One long bony hoof step on dry ground, hard hoof knock with cracking joint and dead leaves",
    },
    "CinderGoliath": {
        "Roar": "Volcano titan roaring, earth-shaking monster roar with erupting lava, grinding boulders and a blazing furnace, epic boss",
        "Death": "Volcano titan dying, enormous roar crumbling apart, rocks collapsing, lava hissing and the furnace going out",
        "Idle": "Volcano titan breathing, huge slow furnace breaths, bubbling magma, grinding stone and deep chest rumble",
        "Body": "Roaring furnace fire, bubbling magma and grinding boulders with a deep monster growl, continuous and dense",
        "Attack": "Volcano titan swinging, short enormous roar with grinding boulders and a burst of flame",
        "Charge": "Volcano titan building power, furnace roaring louder and louder, magma boiling and stone cracking",
        "Spit": "Volcano titan erupting, pressure rumble then lava blasting out with fire and flying rocks",
        "Hurt": "Volcano titan hit, deep furious grunt with cracking stone and hissing lava",
        "Strike": "Giant stone fist smashing the ground, explosive crunching impact, rocks flying, lava hissing",
        "Step": "One titan stone foot step, boulder crushing gravel with hissing embers and deep ground crunch",
    },
}
PARTS = {"L1": ("Roar", "Death"), "L2": ("Idle", "Body"), "M1": ("Attack", "Charge"), "M2": ("Spit", "Hurt"), "M3": ("Strike",), "S": ("Step",)}


def main() -> None:
    path = os.path.join(HERE, "catalog.json")
    with open(path, encoding="utf-8") as fh:
        catalog = [c for c in json.load(fh) if not c.get("monster")]
    for species, prompts in PROMPTS.items():
        assert prompts.keys() == EVENTS.keys()
        for event, text in prompts.items():
            catalog.append({"key": f"raw.{species}{event}", "seconds": EVENTS[event], "loop": False, "prompt": text + END, "monster": True})
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(catalog, fh, indent=1)
    for name, events in PARTS.items():
        print(name, json.dumps([{"text": PROMPTS[s][e] + END} for e in events for s in PROMPTS]))


if __name__ == "__main__":
    main()
