# FrogLib

## 1.32.0

For XIVParty 0.2.6: buffs picked to show first, or never, on the party list (asked for on its CurseForge page), and XIVPlayer 0.12.1.

- Ranks (new, module 1): every class buff with more than one spell ID (its ranks and same-named variants within a class, 425 of them), made from the game's spell tables by _tools/make_ranks.py. Ranks.Of(spellID) gives all of a buff's IDs, Ranks.Set(list) a set of every rank of every listed spell, for an AuraContainer's spell-ID filters: a list made from your rank of Rejuvenation then covers another druid's, and yours after the next rank. The data is one string, searched when a list is built and never turned into tables.
- UI (module 15): new UI.SpellList, XIVPlayer's buff list editor moved in so XIVParty can use it too: a spell ID box (the name shows under it) with Add ID, "Pick from my current buffs", and the list with X, and Up and Dn when the list is ordered. Its picker opens beside a window, or beside the one a function gives.

## 1.31.0

For Lorebound 0.3.24: its world map "!" and tracked quests' markers were hidden under OpenMap's stitched map, and its windows closed on Escape through UISpecialFrames.

- MapPins (module 4): while OpenMap's stitched map shows, a set's pins sit above its art (the level OpenMapAPI.ArtTopLevel gives), and back at the map's own pin level when it doesn't. They follow OpenMap's switch between its map and Blizzard's (its OpenMap_StitchedChanged callback), and its art being built after the map first opens. Only OpenMap's API is read.
- Util (module 7): new Util.EscapeCloses(window), moved out of UI so an addon without UI can use it: Escape closes a window of ours by its own key handler instead of UISpecialFrames, whose closing pass runs every window after our name as ours. Lorebound's journal and share window use it.
- UI (module 14): settings windows use Util.EscapeCloses; nothing else changes.

## 1.30.0

For StatSheet 0.8.6, XIVExp, XIVPlayer, XIVTarget and FrogUI: EllesmereUI 10.1 renamed its fonts.

- Media (module 7): EllesmereUI 10.1 renamed its bundled fonts and dropped the old files (Expressway.TTF is EUI Highway.ttf now, Expressway Bold.ttf EUI Highway Black.ttf), so every addon whose default or saved font named Expressway drew in its fallback instead. SetFont and SetNameFont now hand an EllesmereUI path to EllesmereUI's own CurrentFontPath, which gives the file's current name (an older EllesmereUI, which still has the old files, lacks it, and the path is used as it is). Nothing saved is rewritten, and Wanted still gives the path as asked for. New Media.Current(path) does the same for an addon's own use. The renamed faces have all 66 Russian letters, as Expressway did, so a Russian client keeps them.
- UI (module 13): a font dropdown ticks the font a setting holds when it was saved under EllesmereUI's old name, where it ticked nothing.

## 1.29.0

For XIVPlates 0.6.3: enemy players in class colours in battlegrounds too, and crowd control clear of the threat text. Both asked for on its CurseForge page.

- Color (module 5): Color.Unit's rules can carry hidden = true (with class): where the game hides a player's class (battlegrounds, arenas), the game's colour for it all the same, as r, g, b that only a widget's colour setter may take, and true after them (plain r, g, b alone, should the game hand the colour back plain). Without it, as before, a hidden class goes on to the reaction colours (so enemy players were hostile red there).
- Gauge (module 6): gauge:SetHiddenColor(r, g, b) paints such a colour: handed as it is to the fill, its ends and the spark, as nothing may be worked out from it, so the line style's core isn't lightened and its glow (a gradient the game won't make from a hidden colour) is off until the next SetColor. A relayout (new height, style, texture) paints it again.
- Plates (module 10): PlaceAuras(..., side, before): given before (a region of the skin's), crowd control's right edge goes on that region's, so the list grows leftward. No offset there, so the region carries the skin's scale (a bigger target plate) and LossOfControlFrame's own scale (Blizzard's aura scale) doesn't move it.

## 1.28.0

For FrogFish's and Kit's game settings, and the arrow LevelRoute and Lorebound's quest tracking follow.

- Arrow (module 3): it does nothing while you stand still, a locked arrow can let the mouse through to the world (opts.clickThrough; FrogRoute's keeps its right-click), the words under it drag it too (with the arrow hidden they were all there was to see, and couldn't be grabbed), and where the game won't say where you are it no longer claims the place is on another continent.
- CVar (module 3): a setting is written only when it differs, numbers compared as numbers (the game hands back "15.000000" for 15, and every needless write runs Blizzard's CVar callbacks as the addon's), and never in a fight, a reload's logout and load included: what a reload in a fight couldn't put back stays in the addon's saved record and goes back once that next fight is over. A setting put back at logout leaves the record, so the next login has nothing to put back; until now every one was written again as the addon loaded, settings Blizzard caches included (FrogFish 0.2's interact icon). While anything's wanted, the settings go back over what the game puts back on its own: after a loading screen (it resets SoftTargetIconGameObject), when account settings arrive, and half a second into or out of the gamepad interface. Under the gamepad interface, which lays temporary values over the soft targeting settings, the value found is put back while you play but the game's default is kept as yours and written at logout, so a temporary value never stays for good. New CVar.GetYours(name) and CVar.SetYours(name, value): your value of a held setting, and another keeper's record of it put back in its place (Kit, when FrogFish fishes beside it).

## 1.27.0

For every public addon's next version: what's new in game, asked for on XIVParty's CurseForge page; numbers typed into settings, with positions to type for the XIV addons; and fixes from an audit of the XIV addons.

- News (new, module 1): a little after the first login since an addon updated, a What's new box shows its notes since the version the player last saw (this version's alone the first time), one box for every addon that updated (an addon loaded later joins a box still open). It comes 8 seconds after the loading screen goes, and not in a fight or a cinematic (a few seconds after). Close or Escape hides it: Escape through a key handler of its own, out of combat, as being on UISpecialFrames would make Blizzard's pass closing windows run as ours for every window after it. It sits at HIGH strata, under settings windows, the game menu and popups. Under the gamepad interface, which has no way to close a window of ours without taking the game's buttons, one line in chat each instead ("XIVParty updated to 0.2.5 - what's new: /xivparty"), and the box turns into those lines if the gamepad interface comes on while it's open. Nothing on a new install, and the notes only count as told once shown, so a logout before then tells them next time. What's told is kept by the newest notes' version, so a release made without new notes (Lorebound's weekly quest list) tells nothing new. The notes are the addon's ns.news, which publish.ps1 writes into its News.lua from CHANGELOG.md (this version and the two before). News.Add(addon, notes, saved, fresh, command) at ADDON_LOADED keeps the version told of in the addon's saved variables (newsSeen). News.Paragraphs gives the notes as paragraphs and bullets for windows of an addon's own (Captain's Log's book, Jerry's controller window); News.Fill lays them out in game fonts.
- UI (module 11): wopts.news = the addon's name puts a "What's new" page after a settings window's own (always scrolling, its bar only when there's more to see); wopts.newsLabel names its tab where "What's new" doesn't fit.
- Options (module 3): an addon's page in Options > AddOns shows this version's notes under "What's new", scrolling.
- UI (module 12): every Stepper, Slider and Mini (so Pair and XY) shows its value in a box that takes a typed number: Enter, Tab, a click elsewhere or the window closing applies it (clamped to the range, rounded to as many decimals as the step has, so a step of 2 still takes 101), Escape puts the shown value back, text with no number in it is ignored ("50%" and "1,5" read as 50 and 1.5). The click-elsewhere check (GLOBAL_MOUSE_DOWN) is only heard while a box is being typed in. - and + no longer snap a value onto the step's grid; they add a step and keep its decimals. A dragged slider still lands on whole steps. New UI.Position(page, text, frame, get, set): a Pair for a frame's saved place as x and y of its middle from the middle of the screen, following a drag while the page shows (checked 5 times a second, only while visible). Pair keeps its two Minis as control.first/second, and Tab goes from one to the other; a Stepper or Mini's control.ShowValue() shows its saved value again. Its maths works from the saved point and the frame's size and scale, so a hidden frame answers too, and keeps the point's own anchors (a drag picks whichever ninth of the screen the frame lands in, and the numbers mean the same whatever it picked); a typed place stays on the screen and on whole pixels, and on a screen whose pixels are bigger than a unit +1 still moves a pixel. It's UI's own, so an addon loading UI without Mover (Busted) needs nothing more.
- Arrow (back, module 2; 1 was the arrow removed in 1.11.0, so an old copy still loaded can't win): FrogRoute's arrow to follow, now shared so LevelRoute (a personal levelling route) can use it too: it turns toward a place, green ahead through yellow to red behind, with how far under it and a label, drags to move, and hides where the game keeps your position secret. Nothing is made until an addon calls Arrow.New, and it ticks only while it shows. Its texture is Media\Arrow.tga, 64x64 RLE (5 KB, from FrogRoute's 17 KB 128x128 one). Fixed on the way: at a size other than 1 the arrow no longer jumps after a drag or a reload (its saved place was read in the wrong units).

From an audit of the XIV addons against what EllesmereUI has learned about Forever:

- Options (module 4): the button that opens an addon's own settings from Options > AddOns no longer closes Blizzard's panel through its Close, which saves every game setting and key binding as if the addon had (taint). It hides the panel and opens the window a frame later, and does nothing in a fight.
- UI (module 12): a settings window closes on Escape through a key handler of its own, out of combat, rather than being on UISpecialFrames (which made Blizzard's pass closing windows run as the addon's for every window after it). A fight starting while the window is open stops it taking keys at once, so it can't hold Escape or a key you press for the fight.
- FSR (module 5): a spell whose mana cost the game hides counts as costing mana, so the five-second rule starts; where the kind of cost is hidden, a drop in your mana decides, as when the spell is. A spell with no cost at all counts as free (it was counted as unknown, so a drop in mana decided).
- Threat (module 8): no Lua error every second on a boss, or wherever the game hides threat, while a plate addon keeps the threat report's snapshot (a hidden value was compared with nothing before it was checked). The snapshot is kept as the numbers once a second in a fight and only worded when the report is asked for (Threat.Capture, Threat.Lines).
- Plates (module 9): a skin can give the plate's click area (skin.clickArea), set right after Blizzard sets its own (when a unit gets the plate, and after each of Blizzard's own updates of it, which would otherwise undo ours), the only moments the game allows it in a fight, and Blizzard's put back when a plate is handed back or the skin gives no area. The threat gap is refreshed three times a second by a looping animation instead of a script every frame, and a skin with skin.gapText is asked for only the gap's text. The nameplate aura settings are not written on a /reload in a fight (the game blocks them there). skin.tick is gone (nothing used it).
- Cast (module 6): a cast line's script runs only while it writes a time or plays the sample, not every frame of every cast.
- Util (module 6): Say writes to the chat frame itself; print()'s handler taints it (EllesmereUI).
- Unit (module 8): Unit.UsesHealth(template), whether a health change alters a template's text (value, max, percent, or the level, which turns to a skull on a corpse), so a name alone isn't written again on every hit (XIVTarget).
- Swing (module 4): Blizzard's swing bars are left untouched unless an addon fades them; a tracker can start without listening (opts.listen).
- Predict (module 3), Gauge (module 5): an unchanged heal or shield colour isn't painted again, the shield's caps keep their alpha, and the gauges' gradient colours are made once rather than on every layout.

## 1.26.0

For XIVPlayer 0.11.0.

- Icons (module 4): Icons.PREVIEW.pvp, a sample PvP badge (your own faction's) for a frame shown unlocked, so it can be placed. XIVPlayer's new PvP flag uses it; XIVTarget's unlocked sample now shows its PvP icon too.

## 1.25.0

For XIVPlayer 0.10.3 and Personal Resource Tweaks 0.8.7.

- Util (module 5): Util.SpellIDTooltips(wanted) puts "Spell ID: 123" on aura and spell tooltips, which XIVPlayer and Personal Resource Tweaks each added with a copy of their own. Each addon passes a function saying whether its player wants the line (both now have a setting for it); the line shows while any of them does, and only once with both loaded.

## 1.24.0

For Busted 0.1.0 and Kit (Captain's Log and XIVExp use it too).

- Util (module 4): Util.Pattern(template, whole) turns one of the game's message templates (LOOT_ROLL_NEED, LOOT_ITEM_SELF...) into a Lua pattern that reads its values back out of a chat line: %s and %d become captures, everything else is matched as it is, and with whole the pattern is anchored at the end too (a template ending in %s needs it). Languages that number their values (%2$s before %1$s) get a second return saying which value each capture holds. A third return gives each capture's kind ("s" or "d"), so a caller can tell the values apart without reading the template again. Captain's Log (two copies) and XIVExp had their own; they use this one now.
- Util: Util.GamepadUI(), whether the game's gamepad interface is on (Busted leaves the roll frames alone under it).
- UI (module 10): UI.ScrollList takes a row height (26 when left out), for lists whose rows hold two lines.
- ButtonSkin (module 3), for Kit: more button looks. "cropped" is a wide icon: a band across the button's middle, look.crop % of its height off the top and the bottom each (10 when left out), the icon trimmed to keep its proportions, and an action button's key, count and macro name moved onto the band. "circle", "diamond", "hexagon" and "shield" cut the icon, its border and highlights, and the cooldown swipe to the shape, with masks of FrogLib's own (Media\Shapes, drawn by _tools\make_button_shapes.py). look.zoom sets how much of each icon's own edge is trimmed (8%, as before, when left out). Zoom, crop and border change live through Refit; the style is still set when a button is first dressed. The diamond, hexagon and shield borders are widened by ButtonSkin.INSET_SCALE so they look as thick as the square's (Kit's buffs use it too). A cropped button's proc glow is sized to its band. ButtonSkin.Face(button) gives the region a dressed button's look fills, for text that belongs on the icon, and ButtonSkin.Band(button) how far a cropped button's band sits in from its top and bottom (0 otherwise), for art drawn round it. The square, rounded and Classic looks are unchanged.

## 1.23.0

For Jerry's All-in-one 0.1.1.

- Lines (module 5): on one continent's map, a line that crosses to another continent (insts) now carries on past the map's edge the way its end stretch was heading, where it used to stop at its last point on this continent; a line arriving from another continent comes in the same way. Not toward where the other continent sits on the world map: Auberdine's boats sail west to the Eastern Kingdoms, which the world map puts east.
- MapPins (module 3): the mouse hovers the pins of sets made with pad = true through the same watcher as the gamepad's cursor, so where pins overlap, the one whose middle is nearest the mouse wins. The game gave the one on top, and one mostly under another could never be hovered. Their OnEnter and OnLeave are moved aside as they're made; the pins keep their mouse motion, so the map's own pins under them aren't hovered. The mouse hovers only while it's on one of these pins (IsMouseMotionFocus, asked only of the pins it's inside, so no table is made), so the bare map, a window over it and the map's own pins hover nothing; a window opening over the hovered pin under a still mouse lets it go.

## 1.22.0

For FrogPlates 0.3.5, Kit (FrogFrames 0.1.5 went into Kit) and Jerry's All-in-one.

- MapPins (module 2): pins can answer the gamepad's map cursor. The game's soft cursor only hovers its own pins, so for sets made with pad = true, one watcher (only while the map is open) finds the pin nearest the soft cursor across all of them and calls its OnEnter / OnLeave, as the mouse would; it looks again only when the cursor, the map or the pins move, and lets go while the mouse is what moved last. MapPins.SoftCursor() gives that pointer to anyone else who wants the same rule. Sets that don't ask (Kit's, FrogUI's, CaptainsLog's) are left as they were. For Jerry's All-in-one.
- MapPins: MapPins.Tip(pin, title, lines) and HideTip(pin), a pin tooltip of FrogLib's own, never GameTooltip, as EllesmereUI's map pins do (the soft cursor shows the map's own pins on GameTooltip, and Blizzard's tooltip code run from ours runs tainted). Not shown in raid, battleground or arena fights, as Ellesmere's.
- Lines (module 4): a line can cross instances: give it insts, the instance of each point, and the world map draws each stretch where it belongs (a boat from one continent to the other); the minimap skips stretches that aren't all on yours. A layer made with minimap = false no longer makes a hidden frame on the minimap. For Jerry's All-in-one.

- Threat (module 7): new Threat.SetPercentText(lead, share, unit) writes the game's own threat %, as its target frame shows it with threatShowNumeric on: your lead over the next highest while you're tanking (UnitThreatPercentageOfLead, 130% = 30% ahead), otherwise your raw share. The numbers are only written, never read, so it works on units whose threat the game hides from addons. Whether you're tanking picks which of the two font strings shows (SetAlphaFromBoolean when that's hidden too). It's coloured by the threat state when that can be read.
- UI (module 8): a sidebar window's search opens the closed sections (UI.Sections) its hits are in and marks them, as the tabbed window's always did (Kit's one settings window holds pages built with sections). Module 9: its page list scrolls with the mouse wheel when it's longer than the window (a thin bar shows where), keeps the chosen page's entry in view, and a page's scroll bar only shows when the page is longer than the window.
- Plates (module 8): Plates.NoteThreat(unit) takes the /fp threat snapshot, for a skin whose threat text isn't ThreatText's (FrogPlates' game %).

## 1.21.0

For FrogUI and StatSheet.

- New FrogLib.AuraHidden(spellID): whether the game keeps that spell's aura from addons just now (in combat, in an instance), when an aura lookup would read it as missing. Plates' Righteous Fury check uses it, as do FrogUI's and StatSheet's, in place of a copy each.

## 1.20.0

For FrogFrames 0.1.4, FrogPlates 0.3.4 and XIVPlates 0.6.1.

- Plates (module 7): AuraSettings no longer writes the game's nameplate debuff settings while you play. Blizzard caches those settings (CVarCallbackRegistry), and a write from an addon fills the cache under that addon's taint, so every plate set up afterwards ran tainted and errored on its secret health (CompactUnitFrame_UpdateHealPrediction). It notes what the skin wants and writes it at PLAYER_LOGOUT (a reload too), when the cache goes with the session. It returns true when the skin's wish just changed and the game's settings differ, so the skin can ask for a reload.
- Media: the Frog bar textures (Matte, Soft, Grain, Satin, Inset, Brushed, Stripes and the four Dark ones) come with FrogLib now (Media\Bars), so every Frog Wizard addon offers them under "Frog" without FrogUI. New Media.Bar(name) gives one's path, and Media.Fix(path) turns a setting saved with FrogUI's copy into FrogLib's.
- Media: MicroArt(name, state) gives a Classic micro button's art: the game's own, or for the three Forever changed (Main Menu, Socials, Quest) the originals in Media\Micro, from the Anniversary client (_tools/make_classic_micro.py).
- Unit: the coloured level follows the game's own target frame: the effective level (what a level-scaled player is), a skull on a corpse, the difficulty colour only on something you can attack, and gold on friendly NPCs and players (they were coloured by difficulty).
- Unit: new Unit.DifficultyColor(unit, level), the red/orange/yellow/green/grey for how hard a unit is for you: the game's own answer first, then worked out from the levels with Classic's rules and colours when its helpers or colour table are missing. Unit.Level uses it.

## 1.19.0

For StatSheet and FrogProt.

- Tank: threat multipliers are Forever's own (read from its spell data), not Classic's. Defensive Stance x1.8 (was x1.3), Bear Form x2.15 (was x1.3), Gladiator Stance x0.7. Defiance multiplies Defensive Stance's threat only with a shield on, by its rank on Forever's talent tree (7/13/20%). Righteous Fury is x1.33 on everything and x2.23 on Holy (+33% and +90% added, the total Forever's other Righteous Fury spell states; Tank.Threat's third return is the Holy multiplier). Feral Instinct and Improved Righteous Fury no longer count (on Forever they're Swipe damage and damage taken), and Blessing of Salvation is gone (Forever has none). New Tank.TalentRank reads a talent's rank from the tree.

## 1.18.0

For XIVPlates 0.6.0.

- Nameplates: a skin that shows friendly plates outside your group can ask for their health too, to draw a health bar on them. Those plates then listen for their health and level as well as their name, faction and flags; without the ask they still never hear their health.

## 1.17.0

For StatSheet 0.7.0, FrogUI and FrogProt.

- SpellPower (new): a spell's average damage or healing with your spell power in, read from the game's own tooltip with a pattern and coefficients the addon carries (made by _tools/make_spell_power.py), counting the lower spell power of spells learned before level 20. FrogUI's action button averages moved here, so StatSheet's heals use the same reading.
- Tank: an item's stats read off its tooltip (defense, dodge, parry, block, green hit and crit) are kept by link, so a tooltip shown again (bag buttons refresh it five times a second) doesn't read it again.

## 1.16.0

For StatSheet 0.6.3 and FrogProt.

- Tank: hit chance counts hit rating from gear as well as hit from talents and buffs, adding the two up as Forever's own character sheet does. Melee hit read only the talent part (a paladin with Precision and 3.9% from gear showed 3%, not 6.9%), and there's now ranged and spell hit read the same way.

## 1.15.0

For XIVPlates 0.5.0.

- Nameplates: a skin can ask for every other friendly plate (NPCs, pets and players the game calls friendly, not objects or widget-only plates) as a plate of its own showing only the name, so friendly names can take the addon's font. Like party plates, they stay Blizzard's in dungeons and raids, where the game keeps friendly plates for itself. A friendly plate that turns hostile or joins your group gets an enemy's or a party plate at once (and a name plate again once it's friendly), and someone leaving your group goes back to a name plate. The game's soft-target icon (the gamepad's interact cursor) stays visible on a name plate. A name plate listens only for its name, faction and flags, and never to its health.

## 1.14.0

For EnmityList 0.5.0 and the new XIVParty.

- Threat: an addon that asks (EnmityList) has an enemy's threat read through your focus or mouseover when either is that enemy, not only through your target: threat reads as hidden through a nameplate but plainly through those, so EnmityList can show your lead on more enemies than the one you're targeting. The nameplates keep reading only your target's: they look on every threat change of every plate, and in a raid each lead means asking all 80 others. Where the game hides threat altogether, nothing changes.
- Gauges: a "pale" style, FFXIV's party list bar (the framed capsule in a thin pale rim, flat), and lost health draining away in red past the fill (EnableLag), both for XIVParty.
- Colours: FFXIV's HP green and the names and colours of each power (MP, TP, RP, FP), shared by XIVPlayer and XIVParty.
- Units: one range check for group members (faded by the game itself where it keeps the answer hidden), shared by FrogFrames and XIVParty.
- Mover: a frame that holds secure frames (XIVParty's) can't be dragged in combat, where moving it would be blocked; the drag does nothing until the fight ends.
- Units: "Dead", "Ghost" or "Offline" for a unit with no health to show (XIVParty).

## 1.13.0

More of what EllesmereUI has learned about taint on Forever, for the world map and chat.

- MapPins (new): an addon's own pins on the world map, the way EllesmereUI draws its map markers: plain frames on a layer of ours over the map's canvas, placed when the map tells a data provider of ours it has shown, changed map, zoomed or resized. Never the map's own pins or pin pools (acquiring one runs the map's code from ours, marking its scroll container dirty under our taint, and Blizzard's quest pins read that before a call blocked in combat), no hooks on the map, nothing of Blizzard's written. Pins can keep one size on screen or zoom with the map, sit at the level of the map's own pins they're named after, and pass a mouse button on to the map (set out of combat). They're only drawn again when the map, its size or the addon's data changed (a change of map comes as several of the map's calls in a row), and never while the map is hidden. MapPins.Link makes a map pin link for chat: clicked, the game opens the map there itself (the map is never opened, moved or super-tracked by an addon's code). FrogUI's flight points and cave pins and Captain's Log's pins use it.
- Chat: lines printed during combat (ns.Print from FrogLib's printer, and the new Util.Say for plain lines) wait for combat to end: a line printed in combat taints the chat history. The nameplate threat report's lines too. A refusal ("not in combat") goes in the game's red error text over the screen instead (Util.Warn), as EllesmereUI does; the aura picker's does. Each addon's own printer gets this once it's released with FrogLib 1.13.0 (a printer made by an older copy prints at once); from now on printers look Say up as they print, so later fixes reach them.

## 1.12.0

Fixes and savings found by comparing the Frog addons with EllesmereUI, which has met these on Forever.

- Combo points: moving your points to a new target (Seal Fate, a druid's new target) no longer leaves the pips at the old count; they follow the game's own signal for it. They no longer redraw on every energy tick.
- Unit frames: shift-, ctrl- and alt-click on a frame now target too (the game dropped a target click with a modifier held).
- The gamepad UI's target menu (Y) stays open: a hidden target frame now only fades out there, its clicks off, rather than being taken off screen, which closed the menu the moment it opened. Switching to or from the gamepad UI changes it over. What an addon keeps on screen from it (Blizzard's combo points, the target of target) still shows there, and a target of target that isn't kept takes no clicks while the frame is faded.
- Hiding the player frame no longer runs Edit Mode's own layout code when the pet frame's size is put back.
- Cast bars: an interrupted channel (Drain Life, a bandage, Arcane Missiles) shows red "Interrupted" like an interrupted cast, rather than ending as if it had finished. A red bar no longer carries over to your new target. A cast that can't be interrupted shows grey even while the game keeps that secret, with the line style's spark still on top.
- Swing timers: the off-hand and ranged bars no longer pop up mid-fight for an empty hand when a haste proc makes your attack speed secret. Out of range now comes from the game's own range event (it's switched on).
- Names: other people's names in Russian, Korean or Chinese now draw in every font, on an English client too (a Latin-only font left them blank). Names use a font family: your font for Latin letters, the game's for the rest, keeping their drop shadow. On a Chinese client names are drawn at the size you chose (the lift Chinese letters get beside Latin ones is only for other clients).
- Threat: your target's plate shows your lead in numbers again (threat reads as secret through a plate, plainly through your target). Your target's plate is found by its plate, which works where the game hides whether two units are the same.
- Nameplates (FrogPlates, XIVPlates):
  - A mob whose plate came up before the game knew it was hostile, a duel, or a PvP flag going on or off now gets the right plate, decided again as it changes.
  - The quest "!" shows only for your own objectives, not your groupmates'.
  - A damage dealer playing alone no longer sees every mob in the danger colour.
  - Paladins: Righteous Fury (Forever's own versions too) keeps the plates in tank colours through a fight, even while the game keeps your auras secret.
  - A plate reused for a new mob can no longer be hidden by the old one going.
  - Blizzard's cast bar font comes back on plates handed back.
  - Picking a target whose plate isn't up yet (far off, out of sight) dims the other plates once its plate shows, and they come back to full when its plate goes out of view again.
  - A quest "!" missed because the game didn't have the mob's tooltip yet is looked for again.
  - The Forever border stays on whole screen pixels as plates grow with distance or for your target (Borders: the Forever frame can sit on a frame that ignores its parent's scale).
  - Less work:
    - A new plate looks at its own target state, not every plate's.
    - Nothing runs every frame out of combat.
    - Cast times are written by an animation rather than a script on every casting plate.
    - Plate settings are written to the game only when they change (each write made Blizzard refresh every plate).
    - A quest tooltip is read once per plate.
    - A new spell or stance repaints the plates only when your execute or tanking changed.
    - A friendly plate (a city's townsfolk) is looked at again only once it can be attacked.
- Five-second rule: your mana is only listened to from your first fight, or a cast whose spell the game keeps secret, on (the one case that needs it); warriors and rogues listen to nothing.
- Smaller things: dragged frames land on whole screen pixels (crisp 1 px borders); a screen size of 0 mid display change no longer breaks pixel sizes; a font file that won't load is retried by one timer at a time, and a newer font setting stops the retry; settings the game can't take in combat wait without listening for combat's end all the time; button looks and font settings keep their notes in FrogLib's own tables, never on Blizzard's buttons and text.
- Route lines (FrogRoute) hear the world map showing, changing map and zooming through a map data provider, which the map runs sealed off from its own code, rather than hooks on the map that ran inside it.
- New: `Threat.Readable(unit)`, `Media:SetNameFont`, `Media.Wanted(fontString)`, `ButtonSkin.SetSlot`/`Slot`/`IsClassic`, skins' optional `targetPlate(plate)`, `Driver:Update`'s fourth argument (a channel stop's interrupter), `Borders.Forever`'s fourth argument (the frame its textures go on).

## 1.11.1

- Cast: a cast bar's time left ("1.4") is written twenty times a second rather than every frame (its tenths only change ten times a second), so FrogFrames' and XIVTarget's cast bars do a third of the work while a cast runs, less at high frame rates.
- MinimapView: `Across(zoom)`, how many yards the minimap shows at each zoom level, for FrogUI's totem zoom.

## 1.11.0

- FSR: the strip that shows the five-second rule under a mana bar (a fill and a spark running across the five seconds), written once for FrogFrames, Personal Resource Tweaks and XIVPlayer, which each had their own.
- FSR: the five-second rule's watcher reads your mana once for each change, not twice (it heard two events for each), so FrogFrames and Personal Resource Tweaks do a little less while your mana moves.
- MinimapView: where a place in the world falls on the minimap (its scale, your place, the turn of a rotating minimap), for anything drawn over it. Lines' routes (FrogRoute) use it, and so does FrogTotems' totem areas. The scale now comes from the game's own minimap reach where it has one, rather than a table of zoom levels, so routes line up with the minimap at every zoom, indoors too.
- ButtonSkin: FrogUI's button looks (rounded like the cooldown manager, square, or Classic's 1.x slots, in a border of any thickness and colour) for any button or icon, so FrogTotems' timers can wear them too.
- Util: `Knows(spellID)`, whether the character has a spell (learned, talents and passives too, or in its spellbook), for the add-ons that each had their own.
- Tank: weapon skill past your level's cap (racials, Edgemaster's Handguards) now lowers your chance to miss, following the curve of Forever's own hit table: a 305 sword against a raid boss misses 5.4% of the time, not 9%. `Tank.MissChance` and `Tank.SkillOver` are new.
- Tank: a druid in Cat Form makes 71% threat, as rogues do; the threat multiplier (StatSheet, FrogProt) counts it.
- Nameplates (FrogPlates, XIVPlates): each plate hears only its own unit's events, not every unit in the group or raid, so busy raids cost far less; nothing runs every frame while no enemy plate is up; a plate coming back into view is laid out once rather than three times; a settings change restyles plates for your target once, not once per plate; threat colours check your stance once per pass, and Threat's lead over the next highest checks who's in your group once a frame rather than for every plate. Fixed: a friendly plate that reuses an enemy plate's frame no longer sometimes shows its cast bar and auras where the enemy style had put them, and turning the style off puts Blizzard's auras back in their own places.
- UI (6): settings windows build each page the first time it's opened, so the first open is quicker and pages you never visit take no memory (search still finds words on every page); each control a kit hands out is made once and kept, so XIVPlayer's and XIVExp's text updates no longer make a throwaway function on every change.
- Less work and garbage throughout: class colours (Color) and XIV gauges (Gauge) make no new tables per update and skip repainting an unchanged colour; heal prediction (Predict) reuses its table and sets its maximum only when it changes; fades gated by hidden health (Curve) find their curve without building a string; the five-second rule (FSR) ignores rage and energy and its spark follows the fill without re-anchoring; combo points (Combo) redraw once per change and ignore mana; cast bars (Cast) stop rewriting an empty time every frame; raid marks and icons (Icons) reuse their markup; Hider no longer lays out every hidden frame again when asked to hide one that's already hidden; the layout grid (Grid) repaints its centre line only when it changes; route lines (Lines) redraw only when you move or turn, and zooming the world map only rescales them.
- Swing (2): a timer shown only in combat no longer checks your target, each hand's record is reused, the tracker stops watching addon loads once Blizzard's swing bars are in, and `Tracker:Listen(on)` lets a timer that's switched off stop listening (it still times swings, so turned on mid-fight it shows the running one).
- Unit (4): `Unit.SetText` takes the values its addon has just read (`opts.values`), so a health text doesn't ask the game again.
- Arrow is gone: the waypoint arrow moved into FrogRoute, its only user, so every add-on's copy of FrogLib is about 70 KB smaller.
- Smaller: the Forever frame texture is saved compressed (the same picture), and the package leaves out this changelog.
- Nameplates: a skin can ask for your group's plates too (`skin.party()`; XIVPlates' party plates): party and raid members', never yours, their pets' or one the game keeps to itself (friendly plates in dungeons and raids). Each has `plate.friend` set and hears only its health, name, level and faction: no threat, quest or execute updates, nothing every frame. Someone joining or leaving your group has their plate taken over or handed back at once, with Blizzard's cast bar and auras in Blizzard's places, so nothing is out of place; a party member you duel gets an enemy's plate for the duel. The group is watched only while a skin asks; FrogPlates doesn't, and works as before.
- Nameplates (FrogPlates, XIVPlates): the spell's name on an enemy's cast bar is crisp. Blizzard draws it scaling smoothly with the plate, at in-between pixel sizes, which smeared it into a blurry, too-bold look next to the sharp cast time. It snaps to whole sizes now, like the rest of the plate's text.

## 1.10.1

- Fonts on Russian, Korean and Chinese clients: a font without that language's letters (Michroma, or the game's Latin-only Friz Quadrata, Morpheus and Skurri) drew names in it blank. It's swapped for one that has them as it's drawn: the game face's Cyrillic version, the addon's own fallback font, or the game's font for that language. Your font settings stay as they are.

## 1.10.0

- UI: every settings control can take a settings table and the setting's name in place of its get and set functions: `UI.Checkbox(page, "Text", db, "key")`. A colour swatch set up this way changes the colour in place.
- Tank: `Shares` hands out shares of 100% in the game's order, for attack tables (StatSheet's).
- Text: `Shadowed(parent)`, a font string with the soft shadow the bars' text has, written once for the addons that each had their own.
- Text: `Coins(copper)`, money with its coin icons as the game writes it, for the three addons that each had their own.
- Borders: `NineSlice`, eight textures laid out round a region as a nine-slice of any art (the Forever frame's, FrogFrames' bevel and glow).
- Cast: `NewLine`, the cast line the target and unit frames draw (gold, grey when it can't be interrupted, held in red when it's interrupted, a sample while unlocked), written once for the four that each had their own.
- Secure: `Watch(button, active)` shows a click button while its unit exists, or keeps it hidden.
- Under the hood: clearer names and shorter notes throughout. Nothing else works differently.

## 1.9.0

- Predict: heal prediction on a health bar, as Blizzard's frames draw it: your incoming heals, everyone else's and shields, one after the other past the health. FrogFrames', now shared.
- Gauge: incoming heals on the FFXIV gauges (XIVPlayer's HP gauge), in Blizzard's teal, with the shield starting where they end.

## 1.8.0

- Tank: `ReplacedEach` gives every way an item could go in. A ring or trinket, with both worn, is compared with each one.

## 1.7.1

- Secure: right-clicking a unit frame with the gamepad UI on opens its menu beside the frame (it failed with an error, as the hidden menu button had no place on screen).

## 1.7.0

- Tank: a one-hand weapon is compared with your main hand unless your off hand holds a weapon too (it was compared with a shield or off-hand item when that had the lower item level).
- Tank: the combat maths for melee and tanks, out of StatSheet so other add-ons can share it: effective health, armor against an enemy's level, where an enemy's swings go (misses, dodges, parries, blocks, crits, crushing blows), the defense that stops a boss critting you, the hit you need, your threat multiplier, and what an item would change if it replaced what you wear (which slot, a two-hander for both hands, the weaker ring or trinket, an off-hand weapon at half). Each sum can take made-up numbers, to ask "what if".

## 1.6.0

- Arrow: a waypoint arrow that turns to point at a place (green ahead, through yellow to red behind), with how far it is and what's there under it, dragged where you like. FrogGuide's, now shared, and FrogRoute's.
- Lines: lines drawn over the world map (they pan and zoom with it) and the minimap (around you, clipped to its round or square edge, turning with it), for routes; and the minimap's sums for pins.

## 1.5.0

- Options > AddOns with the gamepad interface: the Frog Wizard pages no longer upset the game's gamepad navigation. The list of add-ons on the Frog Wizard page is made at login rather than each time the page opens, the options window stays open in gamepad mode when you open an add-on's settings (they show over it), and a button only does anything while its page is the one showing, so a gamepad cursor left behind on the page before can't open the wrong add-on.

## 1.4.0

- Plates: the machinery for restyling enemy nameplates, out of FrogPlates so XIVPlates can share it. It takes the plates over (Blizzard's made see-through, its cast bar and auras kept), follows casts you can't interrupt and the time left on them, works out execute range, quest targets, threat colours and text, and tells the addon's skin when to build, lay out and fill in each plate. One addon drives the plates at a time.

## 1.3.0

- Debuff borders in their dispel type's colour on every add-on's aura rows (FrogFrames, FrogTarget, XIVTarget, XIVPlayer, Personal Resource Tweaks): magic blue, curse purple, disease brown, poison green, the game's own colours, worked out by the game so they show even when the type is hidden from add-ons. Debuffs with no type keep the row's own border colour.
- Every tabbed settings window has a search box under its tabs: the words with your text on them are marked on every page, closed sections with a match open while you search (and close again after), tabs with nothing are dimmed, and the window moves to a page with a match (scrolled to the first) when the open one has none.
- Hiding a frame can leave it where it is and only make it invisible, for frames whose own code needs their parent (Blizzard's experience bar, which broke Edit Mode with a Lua warning when moved).
- Settings windows can have a sidebar instead of tabs: the pages listed under headings, with a search box that keeps only the pages with your words on them and marks the words.
- Settings pages in columns of headed groups (a gold heading with a faint rule under it), so every add-on's settings can be laid out the same tidy way.
- Combo points drawn as art: one point's opacity from your count, worked out by the game when the count is hidden (FrogFrames' vanilla combo points).
- A "SHADOW" font outline ("Drop shadow" in every add-on's outline choices): no outline, a soft black shadow under the text instead, set by FrogLib's font setter (at least a whole screen pixel, so small text such as nameplates' still shows it) and taken off again when another outline is chosen.
- A fourth shared border: Classic's action bar frame, the carved stone round each button of the old bar (Blizzard's own art), at a whole number of screen pixels per texel so it stays crisp. FrogFrames' Stone look uses it.
- The stat list for your pet too: the game's own pet stats, its damage per second and attack speed, a hunter's pet's happiness, loyalty, training points, experience and the food it eats, and its resistances.
- Your pet's happiness, loyalty, training points and food read through Forever's own pet functions (C_PetInfo), so they show.
- Fading when idle can leave the power out, for a pet: its focus can be hidden from add-ons and ticks on even when full, so it never seemed to settle.
- Game settings several add-ons change, in layers (FrogInteract's all the time, FrogFish's on top while fishing), with your own put back once none of them wants a change, at every logout, and after a crash.

## 1.2.0

- The character sheet's stats as one long list, filled by the game's own stat functions (FrogUI's stats pane and StatSheet's List tab).

## 1.1.0

- Settings controls: the checkboxes, steppers, sliders, dropdowns, colour swatches, text boxes, sections that open and close, and tabbed settings windows every add-on's settings are built from, in one place instead of a copy in each. Dropdowns show the current choice afresh when their page opens, and shift-clicking + or - moves ten steps, in every add-on.
- Saved settings filled in from their defaults, and each add-on's chat messages, from one place.
- FFXIV gauges (the XIV add-ons' and EnmityList's bars, with absorb shields), from one place; FrogTarget's bars share the shields.
- One layout grid for every add-on that's unlocked (FrogTarget, FrogFrames): locking one no longer hides the grid while the other is still unlocked.
- The character window's width when both FrogUI and StatSheet widen it: it grows by both.
- The building blocks of the buff and debuff rows (FrogTarget, XIVTarget, FrogFrames, XIVPlayer, Personal Resource Tweaks), from one place.
- Combo points, the spell lists and aura picker in the settings, showing one of the three border styles, and dragging frames to move them (kept in the add-on's settings only, never also in the game's layout file), each from one place.
- A row of combo point pips any add-on can draw in its own look (XIVTarget's and FrogTarget's new combo points).
- A raid mark that can't be shown now clears instead of leaving the last mark; hidden power types and threat are checked for before anything else is done with them.

## 1.0.0

- First version, on its own: the code Frog Wizard's add-ons share (their "Frog Wizard" options page, texture and font lists, pixel, classic stone and Forever borders, and the threat lead). Each add-on still carries its own copy, added when it's built, so nothing extra needs installing; with several loaded, the newest copy is the one used.
- Hiding Blizzard's frames, for the add-ons that replace them: hidden at once, even in combat, and kept hidden through combat, Edit Mode and loading screens, with what hangs off them (your pet frame, totems, a cast bar locked under the player frame) left on screen. Several add-ons can hide the same frame: it stays hidden while any of them wants it hidden.
- Curves: the game reads a health or power it keeps secret through a step curve, so it can still decide what's shown (an execute range, an empty power bar fading, a fade only at full health).
- Fading when idle: out of combat, at full health, with your power at rest and (if you like) nothing targeted. When the game hides your health, the fade only happens at full health instead of whenever your health stops changing.
- Swing timers: each hand's timer from the game's swings (the weapon's speed standing in when the game hides a swing's length), restarted when you change weapons, when to show them, range, and fading Blizzard's own swing bars, shared by every add-on that hides them.
- Cast bars: reading a cast or channel even when the game hides the spell's name or icon, and when the bar shows: the cast, an interrupt held in red for a moment, a sample while unlocked.
- The five-second rule: when it starts after you spend mana, including casts whose spell the game hides (from the drop in your mana).
- Text templates: the words you type for a bar's text ("value / max  percent"), filled in by the game even when it hides the numbers, with any number of words (more than six used to stop the text updating).
- Unit colours: class colours (a class colour add-on's first), tapped and offline grey, hostile / neutral / friendly, FFXIV's engaged / passive / friend, and power colours, skipping whatever the game hides.
- Unit names, levels (coloured by difficulty, a skull when too high), health and power percentages, class or creature type, and the template words for a unit, safe when the game hides any of them.
- Raid marks that stay visible when the game hides which mark it is, and the leader, role, PvP, quest and class icons by a name.
- Click-to-target buttons with the unit menu on right-click, which still opens on this client.
