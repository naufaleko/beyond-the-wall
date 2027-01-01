// Shared by the three mockups so they differ in presentation only, never in rules or copy.
const SHOT = n => `../../../assets/ui/tutorial_screenshots/${n}.png`;
const S = (id, text, why, mode, keys, pc, mobile) => ({ id, text, why, mode, keys, pc, mobile });

const CHAPTERS = [
  { id: "move", title: "Move", where: "Shelter yard", shot: SHOT("Tutorial_Shot4_NorthGate3DPath"), learn: "Sprint, dodge and stay quiet", steps: [
    S("walk", "Walk forward", "Follow the orange path to each lesson.", "press", ["KeyW"], "W", "Left stick"),
    S("sprint", "Hold to sprint", "Sprinting drains stamina. You also need stamina to fight.", "hold", ["ShiftLeft"], "Hold Shift", "SPRINT"),
    S("dodge", "Tap to dodge", "A tap dodges and a hold sprints. Double-tapping W, A, S or D also dodges.", "press", ["ControlLeft", "KeyQuickShift"], "Ctrl", "DODGE"),
    S("crouch", "Crouch", "Monsters notice you from a much shorter distance.", "press", ["KeyZ"], "Z", "Tap STANCE"),
    S("prone", "Go prone", "This is the quietest way to move, and the slowest.", "press", ["KeyX"], "X", "Hold STANCE"),
    S("light", "Turn on your flashlight", "Monsters see you from farther away at night while it is on.", "press", ["KeyF"], "F", "LIGHT") ] },
  { id: "heal", title: "Heal", where: "Medical Station", shot: SHOT("Tutorial_Shot1_MedicalTriage"), learn: "Match the item to the injury", steps: [
    S("restock", "Hold to restock at the table", "You can always refill to 2 bandages and 1 splint for free.", "hold", ["KeyE"], "Hold E", "Hold the table prompt"),
    S("bandage", "You are bleeding. Use a bandage", "Bleeding keeps draining health until you stop it.", "press", ["KeyH"], "H", "Bandage button"),
    S("splint", "Your leg is broken. Use a splint", "A bandage does not fix a broken leg. Only a splint does.", "press", ["KeyT"], "T", "Splint button"),
    S("medkit", "Your health is low. Use a medkit", "A medkit restores the most health and also stops bleeding.", "press", ["KeyJ"], "J", "Medkit button") ] },
  { id: "melee", title: "Melee and duels", where: "Training dummy", shot: SHOT("Tutorial_Shot5_DuelDummy"), learn: "Attack, lock on, block and parry", steps: [
    S("draw", "Draw your cleaver", "Number keys match the weapon slots at the bottom of the screen.", "press", ["Digit1"], "1", "Tap weapon slot 1"),
    S("lightatk", "Light attack", "Fast and cheap. Chain three hits for a combo.", "press", ["Mouse0"], "Left click", "ATK"),
    S("heavyatk", "Heavy attack", "Slower and costs more stamina, but hits harder.", "press", ["KeyQ", "Mouse2"], "Q or right click", "HEAVY"),
    S("lock", "Lock on to the raider", "Use this against one human enemy. It needs a melee weapon in hand.", "press", ["AltLeft", "Mouse1"], "Left Alt", "LOCK"),
    S("guard", "Move your guard to the left", "Match your guard to the side the attack comes from to block it.", "press", ["FlickLeft"], "Move mouse left", "Drag the guard wheel left"),
    S("parry", "Parry when the ring closes", "A parry staggers the enemy and gives stamina back. Then hit them.", "timing", ["KeyQ", "Mouse2"], "Q or right click", "PARRY") ] },
  { id: "guns", title: "Guns", where: "Training dummy", shot: SHOT("Tutorial_Shot5_DuelDummy"), learn: "Aim, fire and reload", steps: [
    S("drawgun", "Draw your pistol", "You start with one loaded magazine and no spare ammo.", "press", ["Digit2"], "2", "Tap weapon slot 2"),
    S("aim", "Hold to aim", "Aiming tightens your shots.", "hold", ["Mouse2"], "Hold right click", "ADS"),
    S("fire", "Fire", "Gunshots are loud. Nearby monsters will come to look.", "press", ["Mouse0"], "Left click", "FIRE"),
    S("reload", "Reload", "Guns of the same caliber share spare ammo.", "press", ["KeyR"], "R", "RLD") ] },
  { id: "hunt", title: "Hunt", where: "Ring 1, outside the gate", shot: SHOT("Tutorial_Shot6_ScrapHunt"), learn: "Scan, break parts and carve", steps: [
    S("scan", "Scan the area", "Weak points and nearby scrap light up in orange.", "press", ["KeyC"], "C", "SCAN"),
    S("part", "Hit the glowing part", "Weak points take far more damage, and broken parts drop materials.", "press", ["Mouse0"], "Left click", "ATK"),
    S("throw", "Take out a throwable", "Hold left click to throw farther. Press Y to swap between types.", "press", ["KeyG"], "G", "Throwable button"),
    S("carve", "Hold to carve the monster", "Each monster can only be carved a few times.", "hold", ["KeyE"], "Hold E", "Hold the carve prompt") ] },
  { id: "bag", title: "Your bag", where: "Ring 1, then the shelter", shot: SHOT("Tutorial_Shot6_ScrapHunt"), learn: "Slots, a full bag and the Locker", steps: [
    S("bagopen", "Open your bag", "It has 20 slots. Weapons in your hotbar, worn armor and ammo take no space.", "bag:open", ["KeyB"], "B", "Bag button"),
    S("bagfull", "Try to pick up the plate", "Your bag is full, so the plate stays on the ground. You never lose it.", "bag:pickupfull", [], "Pick up", "Pick up"),
    S("bagdrop", "Drop one item to make room", "Select an item, then choose Drop.", "bag:drop", [], "Select, then Drop", "Select, then Drop"),
    S("bagpick", "Pick up the plate again", "Now it fits.", "bag:pickup", [], "Pick up", "Pick up"),
    S("bagstore", "Return to the shelter", "Materials move to your Locker, where you can never lose them. Outside, they drop if you go down.", "bag:shelter", [], "Go to shelter", "Go to shelter") ] },
  { id: "craft", title: "Craft and grow", where: "Artisan Workbench", shot: SHOT("Tutorial_Shot3_ArtisanForge"), learn: "Turn loot into gear and skills", steps: [
    S("smelt", "Hold to use the Smelter", "Step 1 of 3. Turn scrap into alloy.", "hold", ["KeyE"], "Hold E", "Hold the Smelter prompt"),
    S("mold", "Hold to use the Molding Press", "Step 2 of 3. Press alloy into a weapon blank.", "hold", ["KeyE"], "Hold E", "Hold the Press prompt"),
    S("bench", "Hold to use the Workbench", "Step 3 of 3. Craft the item. Materials in your Locker count too.", "hold", ["KeyE"], "Hold E", "Hold the Workbench prompt"),
    S("menu", "Open the character menu", "Spend stat points on Stats, and mastery points on Mastery.", "press", ["Tab"], "Tab", "Menu button") ] },
  { id: "world", title: "Map and missions", where: "North Gate", shot: SHOT("Tutorial_Shot7_TacticalMap"), learn: "Know where to go next", steps: [
    S("map", "Open the map", "The shelter is safe. Rings 1 to 3 get more dangerous as you go north.", "press", ["KeyM"], "M", "Tap the minimap"),
    S("waypoint", "Set a waypoint", "Select a place first. Your mission always has its own marker.", "press", ["KeyF"], "F", "SET WAYPOINT") ] }
];

const WHY_MOBILE = { sprint: "Sprinting drains stamina. You also need stamina to fight.", dodge: "Dodging costs stamina and lets you avoid a hit for a moment.", throw: "Hold THROW to throw farther. Tap CANCEL to put it away.", draw: "Your weapon slots are at the bottom of the screen." };

// Taught when they first happen. Explaining them up front is what made the old tutorial hard to remember.
const MOMENTS = [
  { id: "downed", title: "You are down", text: "A teammate can revive you before the timer ends. If nobody is coming, you can give up and respawn.", key: "Hold Backspace", mobile: "Hold GIVE UP", tone: "bad" },
  { id: "ally", title: "Someone is down", text: "Revive them here. If it is dangerous, drag them somewhere safe first.", key: "Hold E to revive, L to drag", mobile: "Hold REVIVE or DRAG", tone: "warn" },
  { id: "limb", title: "You lost a leg", text: "Pick up the leg and bring it to the injured player. Reattach it before its timer ends.", key: "Hold E", mobile: "Hold PICK UP", tone: "bad" },
  { id: "loud", title: "Your bag is heavy", text: "Sprinting now makes noise that monsters can hear. Walk, or drop something.", key: "B", mobile: "Bag button", tone: "warn" },
  { id: "skill", title: "Your weapon has a skill", text: "Special weapons have one strong skill. Some charge while you hold the key.", key: "V", mobile: "SKILL", tone: "info" },
  { id: "outlaw", title: "You are now an Outlaw", text: "You attacked someone unlawfully. Other players can track you and collect your bounty.", key: "M", mobile: "Tap the minimap", tone: "bad" },
  { id: "ring2", title: "Entering Ring 2", text: "No watchtowers here, so crimes are harder to report. Store valuable loot before you go in.", key: "M", mobile: "Tap the minimap", tone: "warn" }
];

const ITEMS = {
  hatchet: { name: "Tactical Hatchet", type: "Weapon", icon: "blade", stack: 1, sell: 0, use: "Move to hotbar", info: "Fast blade. Good at tearing off monster parts." },
  shotgun: { name: "Shotgun", type: "Weapon", icon: "gun", stack: 1, sell: 0, use: "Move to hotbar", info: "Strong up close. Uses 12 gauge shells." },
  bandage: { name: "Bandage", type: "Medical", icon: "band", stack: 10, sell: 0, use: "Use", info: "Stops bleeding." },
  splint: { name: "Splint", type: "Medical", icon: "splint", stack: 6, sell: 0, use: "Use", info: "Fixes a broken leg." },
  medkit: { name: "Field Medkit", type: "Medical", icon: "kit", stack: 4, sell: 0, use: "Use", info: "Restores the most health and stops bleeding." },
  decoy: { name: "Acoustic Decoy", type: "Throwable", icon: "can", stack: 3, sell: 0, use: "Take out", info: "Makes noise that lures monsters away." },
  acid: { name: "Acid Vial", type: "Throwable", icon: "vial", stack: 3, sell: 0, use: "Take out", info: "Softens monster armor." },
  scrap: { name: "Scrap Receiver", type: "Material", icon: "gear", stack: 5, sell: 22, tier: 1, info: "Found in scrap piles in Rings 1 and 2. Smelt it into alloy." },
  spring: { name: "Tempered Spring", type: "Material", icon: "spring", stack: 5, sell: 26, tier: 1, info: "Found in scrap piles in Rings 1 and 2. Used in guns." },
  plate: { name: "Hound Chitin Plate", type: "Material", icon: "plate", stack: 5, sell: 40, tier: 1, info: "Dropped when you break a hound's armor. Used in armor." },
  gland: { name: "Acid Gland", type: "Material", icon: "vial", stack: 5, sell: 48, tier: 2, info: "Dropped by monsters with acid sacs. Used in acid vials." },
  core: { name: "Behemoth Core Shard", type: "Material", icon: "core", stack: 5, sell: 140, tier: 2, info: "Dropped by the Behemoth. Used in heavy chest armor." }
};
const P = { blade: "M4 20l4-4m-1-3l4 4M10 14L20 4l1 5-8 8", gun: "M3 8h17v4h-8l-2 3H8l-2 5H3l2-8H3z", band: "M5 14l9-9 5 5-9 9zM9 10l5 5", splint: "M7 3v18M17 3v18M4 8h16M4 16h16", kit: "M4 8h16v11H4zM9 8V5h6v3M12 11v5M9.500 13.500h5", can: "M7 6h10v14H7zM7 10h10M10 3h4v3", vial: "M10 3h4M11 3v6l-5 9a2 2 0 002 3h8a2 2 0 002-3l-5-9V3M8 15h8", gear: "M12 8a4 4 0 100 8 4 4 0 000-8zM12 3v3M12 18v3M3 12h3M18 12h3M6 6l2 2M16 16l2 2M18 6l-2 2M8 16l-2 2", spring: "M6 5h12L6 9h12L6 13h12L6 17h12", plate: "M12 3l8 4v6c0 4-4 7-8 8-4-1-8-4-8-8V7z", core: "M12 3l7 6-3 11H8L5 9zM5 9h14M12 3v17" };
const icon = k => `<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linejoin="round" stroke-linecap="round"><path d="${P[ITEMS[k].icon]}"/></svg>`;

const BAG_SLOTS = 20, HEAVY_AT = 15;
const FULL = [["hatchet", 1], ["shotgun", 1], ["bandage", 6], ["splint", 2], ["medkit", 1], ["decoy", 3], ["acid", 2], ["scrap", 5], ["scrap", 5], ["scrap", 3], ["spring", 5], ["spring", 5], ["spring", 1], ["gland", 5], ["gland", 5], ["gland", 2], ["core", 5], ["core", 5], ["core", 5], ["core", 1]];

function createGame(render) {
  const g = {
    device: "pc", ch: 0, st: 0, done: new Set(), msg: null, hold: 0, finished: false, started: false,
    bagOpen: false, bagView: "ready", place: "field", bag: [], locker: { scrap: 14, spring: 9, bandage: 4 }, ground: true, sel: null, moment: null, toast: null, confirm: null
  };
  let holdT = 0, holdRaf = 0, toastT = 0, ringStart = 0;
  const calm = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const draw = () => render(g);
  g.chapter = () => CHAPTERS[g.ch];
  g.step = () => CHAPTERS[g.ch].steps[g.st];
  g.label = s => (g.device === "pc" ? s.pc : s.mobile);
  g.why = s => (g.device === "mobile" && WHY_MOBILE[s.id]) || s.why;
  g.total = CHAPTERS.reduce((n, c) => n + c.steps.length, 0);
  g.chapterDone = c => c.steps.every(s => g.done.has(s.id));
  g.used = () => g.bag.filter(Boolean).length;
  g.atRisk = i => g.place === "field" && i && ITEMS[i.k].type === "Material";

  g.say = (text, tone = "info") => { g.toast = { text, tone }; clearTimeout(toastT); toastT = setTimeout(() => { g.toast = null; draw(); }, 4200); };
  g.fill = list => { g.bag = Array(BAG_SLOTS).fill(null); list.forEach(([k, n], i) => (g.bag[i] = { k, n })); g.sel = null; };

  function enter() {
    g.msg = null; g.hold = 0; g.sel = null; ringStart = performance.now();
    if (g.chapter().id === "bag" && g.st === 0) { g.fill(FULL); g.ground = true; g.place = "field"; g.bagOpen = false; }
    if (g.chapter().id !== "bag") g.bagOpen = false;
  }
  g.goto = i => { g.ch = i; g.started = true; g.finished = false; const f = CHAPTERS[i].steps.findIndex(s => !g.done.has(s.id)); g.st = f < 0 ? 0 : f; if (f < 0) CHAPTERS[i].steps.forEach(s => g.done.delete(s.id)); if (CHAPTERS[i].id === "bag") { g.st = 0; CHAPTERS[i].steps.forEach(s => g.done.delete(s.id)); } enter(); draw(); };
  g.complete = () => {
    const s = g.step(); g.done.add(s.id); g.hold = 0;
    if (g.st + 1 < g.chapter().steps.length) { g.st++; enter(); g.msg = { ok: true, text: "Done: " + s.text }; }
    else { const next = CHAPTERS.findIndex(c => !g.chapterDone(c)); if (next < 0) { g.finished = true; g.bagOpen = false; } else { g.ch = next; g.st = CHAPTERS[next].steps.findIndex(x => !g.done.has(x.id)); enter(); g.msg = { ok: true, text: "Lesson complete. Next: " + CHAPTERS[next].title }; } }
    draw();
  };
  g.skipChapter = () => { g.chapter().steps.forEach(s => g.done.add(s.id)); g.st = g.chapter().steps.length - 1; g.complete(); };
  g.reset = () => { g.done.clear(); g.ch = 0; g.st = 0; g.finished = false; g.started = false; g.moment = null; g.bagView = "ready"; g.fill(FULL); g.ground = true; g.place = "field"; enter(); draw(); };

  g.ring = () => ((performance.now() - ringStart) % 1800) / 1800;
  function startHold() { if (holdT) return; holdT = performance.now(); const tick = () => { if (!holdT) return; g.hold = Math.min(1, (performance.now() - holdT) / 700); document.querySelectorAll("[data-hold]").forEach(e => (e.style.transform = `scaleX(${g.hold})`)); if (g.hold >= 1) { holdT = 0; g.complete(); } else holdRaf = requestAnimationFrame(tick); }; tick(); }
  function endHold() { if (!holdT) return; holdT = 0; cancelAnimationFrame(holdRaf); g.hold = 0; g.msg = { ok: false, text: "Too short. Keep holding until the bar fills." }; draw(); }
  const live = () => g.started && !g.finished && !g.moment && !g.confirm;
  g.down = code => {
    if (!live()) return;
    const s = g.step();
    if (s.mode === "bag:open" && (code === "KeyB" || code === "ui")) { g.bagOpen = true; g.complete(); return; }
    if (s.mode.startsWith("bag")) return;
    if (code !== "ui" && !s.keys.includes(code)) { g.msg = { ok: false, text: `That was ${nice(code)}. For this step: ${g.label(s)}.` }; draw(); return; }
    if (s.mode === "hold") startHold();
    else if (s.mode === "timing") { const r = g.ring(); if (calm || (r > 0.58 && r < 0.9)) g.complete(); else { g.msg = { ok: false, text: r <= 0.58 ? "Too early. Wait until the ring touches your guard." : "Too late. Press just as the ring touches your guard." }; draw(); } }
    else g.complete();
  };
  g.up = () => endHold();
  const nice = c => ({ Mouse0: "left click", Mouse1: "middle click", Mouse2: "right click", ShiftLeft: "Shift", ControlLeft: "Ctrl", AltLeft: "Left Alt" }[c] || c.replace(/^(Key|Digit)/, ""));

  // Bag rules proposed for the real game: stack first, then a free slot, otherwise the item stays where it is.
  function put(k, n) { for (const it of g.bag) if (it && it.k === k && it.n < ITEMS[k].stack) { const m = Math.min(n, ITEMS[k].stack - it.n); it.n += m; n -= m; if (!n) return 0; } while (n) { const i = g.bag.indexOf(null); if (i < 0) return n; const m = Math.min(n, ITEMS[k].stack); g.bag[i] = { k, n: m }; n -= m; } return 0; }
  const did = m => { if (live() && g.step().mode === m) g.complete(); };
  g.openBag = v => { g.bagOpen = v; g.sel = null; if (v) did("bag:open"); draw(); };
  g.pickup = () => { if (!g.ground) return; if (put("plate", 1)) { g.say("Bag full. The plate is still on the ground.", "bad"); did("bag:pickupfull"); } else { g.ground = false; g.say("Picked up 1 Hound Chitin Plate."); did("bag:pickup"); } draw(); };
  g.askDrop = () => { if (g.sel != null && g.bag[g.sel]) { g.confirm = { text: `Drop ${g.bag[g.sel].n} ${ITEMS[g.bag[g.sel].k].name}?`, note: "Anyone can pick it up from the ground.", yes: "Drop item", run: () => { const it = g.bag[g.sel]; g.bag[g.sel] = null; g.sel = null; g.say(`Dropped ${it.n} ${ITEMS[it.k].name}.`); g.confirm = null; did("bag:drop"); draw(); } }; draw(); } };
  g.useItem = () => { const it = g.bag[g.sel]; if (!it) return; const d = ITEMS[it.k]; if (d.type === "Medical") { it.n--; if (!it.n) { g.bag[g.sel] = null; g.sel = null; } g.say(`Used 1 ${d.name}.`); } else g.say(d.type === "Weapon" ? `${d.name} moved to your hotbar.` : `${d.name} is ready to throw.`); if (d.type === "Weapon") { g.bag[g.sel] = null; g.sel = null; } draw(); };
  g.sort = () => { const all = g.bag.filter(Boolean); g.bag = Array(BAG_SLOTS).fill(null); const o = ["Weapon", "Medical", "Throwable", "Material"]; all.sort((a, b) => o.indexOf(ITEMS[a.k].type) - o.indexOf(ITEMS[b.k].type) || a.k.localeCompare(b.k)).forEach(i => put(i.k, i.n)); g.sel = null; g.say("Bag sorted. Matching items were stacked."); draw(); };
  g.move = (a, b) => { if (a === b || !g.bag[a]) return; const A = g.bag[a], B = g.bag[b]; if (B && A.k === B.k && B.n < ITEMS[A.k].stack) { const m = Math.min(A.n, ITEMS[A.k].stack - B.n); B.n += m; A.n -= m; if (!A.n) g.bag[a] = null; } else { g.bag[b] = A; g.bag[a] = B; } g.sel = b; draw(); };
  g.store = i => { const it = g.bag[i]; if (!it || g.place !== "shelter") return; g.locker[it.k] = (g.locker[it.k] || 0) + it.n; g.bag[i] = null; g.sel = null; g.say(`Stored ${it.n} ${ITEMS[it.k].name}.`, "good"); draw(); };
  g.take = k => { if (g.place !== "shelter" || !g.locker[k]) return; const n = Math.min(g.locker[k], ITEMS[k].stack), left = put(k, n), moved = n - left; if (!moved) g.say("Bag full. Drop or store something first.", "bad"); else { g.locker[k] -= moved; if (!g.locker[k]) delete g.locker[k]; g.say(`Took ${moved} ${ITEMS[k].name}.`); } draw(); };
  g.toShelter = () => { let n = 0; g.place = "shelter"; g.bag.forEach((it, i) => { if (it && ITEMS[it.k].type === "Material") { g.locker[it.k] = (g.locker[it.k] || 0) + it.n; n += it.n; g.bag[i] = null; } }); g.sel = null; g.say(n ? `Stored ${n} materials in your Locker.` : "You are in the shelter. Your Locker is open.", "good"); did("bag:shelter"); draw(); };
  g.toField = () => { g.place = "field"; draw(); };

  const typing = e => /INPUT|SELECT|TEXTAREA/.test(e.target.tagName);
  addEventListener("keydown", e => { if (e.repeat || typing(e) || g.device !== "pc" || !live()) return; const c = e.code, s = g.step(); if (c === "Enter" || c === "Space" || c === "Escape") return; if (c === "Tab" && s.id !== "menu") return; e.preventDefault(); if (g.bagOpen && c === "KeyB") return g.openBag(false); if (s.id === "dodge" && c === "ShiftLeft") return g.down("KeyQuickShift"); if (c.startsWith("Shift") && s.id !== "sprint") return; g.down(c); });
  addEventListener("keyup", () => g.up());
  addEventListener("blur", () => g.up());
  addEventListener("pointerup", () => g.up());
  addEventListener("contextmenu", e => { if (e.target.closest("[data-scene]")) e.preventDefault(); });
  let mx = null;
  addEventListener("pointerdown", e => { const sc = e.target.closest("[data-scene]"); if (!sc || e.target.closest("button,[data-ui]") || g.device !== "pc") return; g.down("Mouse" + e.button); });
  addEventListener("pointermove", e => { if (!live() || g.step().id !== "guard" || !e.target.closest("[data-scene]")) { mx = null; return; } if (mx != null && mx - e.clientX > 60) { mx = null; g.down("FlickLeft"); } else if (mx == null || e.clientX > mx) mx = e.clientX; });

  // One delegated listener keeps every option's markup free of its own handlers.
  addEventListener("click", e => {
    const b = e.target.closest("[data-do]"); if (!b || b.disabled) return; const [a, v] = b.dataset.do.split(":");
    ({ start: () => g.goto(0), goto: () => g.goto(+v), skipch: () => g.skipChapter(), reset: () => g.reset(),
      skipall: () => { g.confirm = { text: "Skip the tutorial?", note: "You can replay any lesson from Menu, then Guide.", yes: "Skip tutorial", run: () => { g.confirm = null; g.finished = true; g.started = true; g.bagOpen = false; draw(); } }; draw(); },
      yes: () => g.confirm && g.confirm.run(), no: () => { g.confirm = null; draw(); }, bag: () => g.openBag(!g.bagOpen), pickup: () => g.pickup(),
      sel: () => { g.sel = g.sel === +v ? null : +v; draw(); }, drop: () => g.askDrop(), use: () => g.useItem(), sort: () => g.sort(), store: () => g.store(v === undefined ? g.sel : +v), take: () => g.take(v),
      shelter: () => g.toShelter(), field: () => g.toField(), moment: () => { g.moment = null; draw(); }, retry: () => { g.bagView = "ready"; draw(); } }[a] || (() => {}))();
  });
  addEventListener("pointerdown", e => { if (e.target.closest("[data-act]")) { e.preventDefault(); g.down("ui"); } });
  addEventListener("keydown", e => { if ((e.code === "Enter" || e.code === "Space") && !e.repeat && e.target.closest && e.target.closest("[data-act]")) { e.preventDefault(); g.down("ui"); } });
  addEventListener("dragstart", e => { const t = e.target.closest("[data-slot]"); if (t) e.dataTransfer.setData("text", t.dataset.slot); });
  addEventListener("dragover", e => { if (e.target.closest("[data-slot]")) e.preventDefault(); });
  addEventListener("drop", e => { const t = e.target.closest("[data-slot]"); if (t) { e.preventDefault(); g.move(+e.dataTransfer.getData("text"), +t.dataset.slot); } });

  const bar = document.getElementById("review");
  bar.innerHTML = `<b>Mockup controls</b><label>Device<select id="r-dev"><option value="pc">PC</option><option value="mobile">Phone</option></select></label><label>First-time tip<select id="r-mom"><option value="">None</option>${MOMENTS.map(m => `<option value="${m.id}">${m.title}</option>`).join("")}</select></label><label>Bag<select id="r-bag"><option value="ready">Full</option><option value="some">Half full</option><option value="empty">Empty</option><option value="loading">Loading</option><option value="error">Load failed</option></select></label><label>Lesson<select id="r-ch">${CHAPTERS.map((c, i) => `<option value="${i}">${i + 1}. ${c.title}</option>`).join("")}</select></label><button data-do="reset">Restart</button>`;
  bar.addEventListener("change", e => { const v = e.target.value; if (e.target.id === "r-dev") { g.device = v; document.body.dataset.device = v; } if (e.target.id === "r-mom") g.moment = MOMENTS.find(m => m.id === v) || null; if (e.target.id === "r-ch") g.goto(+v); if (e.target.id === "r-bag") { g.started = true; g.fill(v === "empty" ? [] : v === "some" ? FULL.slice(0, 9) : FULL); g.bagView = v === "loading" || v === "error" ? v : "ready"; g.bagOpen = true; } draw(); });
  document.body.dataset.device = "pc";
  g.fill(FULL);
  // Redrawing replaces nodes, so focus is put back for keyboard users.
  const raw = render; render = s => { const k = document.activeElement && document.activeElement.dataset && document.activeElement.dataset.do; const top = document.querySelector(".win,.two")?.scrollTop; raw(s); const lesson = document.getElementById("r-ch"); if (lesson) lesson.value = s.ch; const w = document.querySelector(".win,.two"); if (w && top) w.scrollTop = top; if (s.confirm) document.querySelectorAll("#game > :not(.veil)").forEach(n => (n.inert = true)); if (s.confirm) document.querySelector("[data-do=no]")?.focus(); else if (k) document.querySelector(`#game [data-do="${k}"]`)?.focus(); };
  (function ringLoop() { const el = document.querySelector("[data-ring]"); if (el) el.style.transform = `scale(${calm ? 1.1 : 2.6 - g.ring() * 1.95})`; requestAnimationFrame(ringLoop); })();
  draw(); window.__game = g; return g;
}

// Markup shared where the wording and controls must be identical in all options.
const UI = {
  key: (g, s) => s.mode.startsWith("bag") && s.mode !== "bag:open"
    ? (s.mode === "bag:shelter" ? `<button class="key" data-do="shelter">Go to shelter</button>` : s.mode === "bag:drop" ? `<span class="key flat">${g.label(s)}</span>` : `<button class="key" data-do="pickup">Pick up plate</button>`)
    : `<button class="key" data-act aria-label="${g.label(s)}"><i data-hold></i><span>${g.label(s)}</span></button>`,
  ring: g => g.started && !g.finished && g.step().mode === "timing" ? `<div class="ring" aria-hidden="true"><i data-ring></i><b></b></div>` : "",
  confirm: g => g.confirm ? `<div class="veil" data-ui><div class="dialog" role="alertdialog" aria-modal="true" aria-labelledby="cq"><h2 id="cq">${g.confirm.text}</h2><p>${g.confirm.note}</p><div class="row"><button data-do="no">Cancel</button><button class="primary" data-do="yes">${g.confirm.yes}</button></div></div></div>` : "",
  toast: g => g.toast ? `<div class="toast ${g.toast.tone}" role="status">${g.toast.text}</div>` : "",
  bagState: g => g.bagView === "loading" ? `<div class="state" role="status"><h3>Loading your bag</h3><p>This takes a few seconds after you join.</p></div>` : g.bagView === "error" ? `<div class="state" role="alert"><h3>Your bag did not load</h3><p>Your items are safe. Try again.</p><button class="primary" data-do="retry">Try again</button></div>` : "",
  status: g => { const u = g.used(); return u >= BAG_SLOTS ? ["Full", "bad"] : u >= HEAVY_AT ? ["Heavy, sprinting is loud", "warn"] : ["Room left", "good"]; }
};
