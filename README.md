# Artisan Ledger (WoW Forever 1.60.1)

Tracks the recipes you haven't learned yet and books the profit or loss of every craft you make. It needs no TSM, Auctionator or any other auction addon, because it collects its own prices. The window is styled after your character's race.

## Installing and updating (GitHub Desktop)

1. Close WoW. Move your old `ArtisanLedger` folder out of `_forever_\Interface\AddOns` (the clone needs that name free).
2. In GitHub Desktop: **File > Clone repository**, pick `Roselaine1/ArtisanLedger`, and set **Local path** to `...\_forever_\Interface\AddOns\ArtisanLedger` (exactly that name, capital A and L).
3. **To update:** open GitHub Desktop, pick ArtisanLedger, click **Fetch origin**, then **Pull origin**, then `/reload` in game.

Your settings and character data live in `WTF\...\SavedVariables`, not in this folder, so updating never touches them.

Without GitHub Desktop: download `ArtisanLedger-v….zip` from the [latest release](https://github.com/Roselaine1/ArtisanLedger/releases/latest) and unzip it so the `ArtisanLedger` folder lands in `_forever_\Interface\AddOns`.

## What's new in 2.18.0: Trends puts what you can make first

- Trends opens on **You make**: the items any of your characters can craft, biggest 7-day moves first. The item's heading says who makes it ("Rose Laine makes it").
- In **All**, **Buy/sell** and **Materials**, what you can make is listed first and marked with a gold *.

## What's new in 2.17.0: PriceSync (web prices, like TSM's desktop app)

- **PriceSync** keeps Umbral Market's prices for your auction house (US PvP Alliance) in the addon: every 10 minutes while WoW is running, every hour otherwise (Umbral Market reads Blizzard's data about once an hour). It's a plain script in `tools/PriceSync/`; it only downloads prices (data, never code) and writes them to `WebData.lua` in the addon folder.
- **Install:** double-click `tools\PriceSync\Install-PriceSync.cmd` once. It starts with Windows and sits minimized in your taskbar as "Artisan Ledger PriceSync". **Remove:** `Uninstall-PriceSync.cmd`. Its log is `tools\PriceSync\PriceSync.log`.
- **In game** (after a `/reload` or login): where Umbral Market's price is more than an hour newer than your own scan, or you have no scan of the item, the ledger uses it, and tooltips say "Market value (Umbral Market)". Each new snapshot also goes into your price history, so the Trends graphs keep moving between your own scans.
- Data by Umbral Market: https://umbralmarket.com/forever. `WebData.lua` is never committed to GitHub (their terms ask that the data not be republished).

## What's new in 2.16.0: price trends with graphs

- **A Trends window** (the **Trends** button at the top of the ledger, or More > Price trends). On the left: everything you craft or craft with that has price history, biggest 7-day moves first, with tabs for **Moves**, **Buy/sell** (only what's 20% or more off its 30-day average either way), **Crafts** and **Materials**, and a search box. Shift-click an item to search the AH.
- **The graph:** the price over **3 days** (every scan, by the hour), **30 days** or **120 days** (the day's low), the 30-day average as a faint line, and how many were listed each day as blue bars along the bottom. Hover anywhere on it for the date and price.
- **Under it:** now, 24-hour and 7-day change, 7- and 30-day averages, the 30-day range, how many are listed and how many sell a day, and a plain call: cheap (a good time to buy), expensive (a good time to sell) or normal.
- Each scan now also keeps the hourly price for 3 days and the listed quantity for 120 days for these items; your existing history (up to 19 days for 1,186 items) shows straight away.

## What's new in 2.15.0: disenchant odds learn from you

- **Every disenchant you do is recorded:** which item went in (the one the game locks in your bags while you cast) and exactly what came out. Results are kept per group (quality, level band, weapon or armor), so disenchanting one level-28 green teaches the ledger about every level 26-30 green.
- **The odds mix your results with the tables,** weighing yours more the more you do: after 10 disenchants in a group they count as much as the tables, after 30 three times as much. The DE tab and recipe page say how many of yours they're based on ("81% odds of beating the cost, 23 of your disenchants"), and bag tooltips and disenchant deals use the same numbers.

## What's new in 2.14.0: disenchanting for profit

- **DE tab: crafts ranked by the odds that disenchanting them beats what they cost.** For every craft you know that can be disenchanted, the ledger works out each possible result (every dust, essence and shard amount, at its chance and today's auction price, after the cut), then shows the **odds** that one disenchant is worth more than the materials, and the **average profit**. Highest odds first. On Forever any enchanter can disenchant anything (no skill or level needed), so the tab shows as soon as any of your characters has Enchanting.
- **The recipe page says it too:** "Disenchant it: ~6s 46c each, 81% odds of beating the cost".
- **Gear on the auction house to buy and disenchant.** Each scan now also finds weapons and armor listed for less than they disenchant for. A deal is only bought at or under your limit (Options: "Gear to disenchant: at most", default 80% of the average value) *and* never above the price where the odds of profit fall under 50%. They show in purple as "DE" in the shopper, one press per listing.
- Disenchant results follow the Classic tables Forever uses (dust, essence and shard chances by level); the chances for epics are an estimate.

## What's new in 2.13.1: deals fixed (profit vs. savings)

- **Only "flips" are profit.** A flip is an item listed for less than a vendor pays for it: buy it, vendor it, keep the difference. These show in green as "+gold".
- **Cheap materials are savings, and only for what you need.** They now show in blue as "saves", only for materials on your shopping list, and never more than you still need. Before, any material your recipes use counted, up to 200 of it, and the "+gold" made it look like profit you'd get by vendoring it. You wouldn't.
- **"Usual price" no longer lags a falling market.** It's now the lowest of the 7-day median, the 3-day median and yesterday's price. With the raids opening on December 9, raid materials (Bottled Screams, Lich's Index Finger, Undeath Engine) dropped to a fifth of last week's price, and the old 7-day average made every one of them look like a bargain.
- The header splits the route: "+12g, saves 4g in 9 presses".

## What's new in 2.13.0: one press per purchase, the best route first

- **Your limits.** Options > prices: "Vendor deals: pay at most" (default 95% of what a vendor pays) and "Cheap materials: at most" (default 70% of the usual price). Nothing above them is ever bought.
- **The route is ordered by gold per key press.** A material is one purchase however many you buy; gear and other single items are one purchase per listing. The shopper runs the deals worth the most per press first, and its header shows the whole route: "5 deals: +3g 40s in 9 presses".
- **One press = one purchase.** The shopper asks the auction house for the exact price as soon as the search is back, so your press is the purchase itself (if the game insists on a press for the asking too, the button just asks first). Separate listings under the limit are bought one press each, cheapest first, with no new search in between, then it moves straight on to the next deal.
- One press per purchase is the game's rule for every addon; the "Buy next" key (Key Bindings > AddOns > Artisan Ledger) makes that press anything you like, so you can hold your hand on one key and run the route.

## What's new in 2.12.0: deals

- **Every auction house scan now looks for deals,** and tells you in chat (once per deal, with a sound):
  - **Under vendor price:** anything listed for less than a vendor pays for it. Buy it, sell it to a vendor, keep the difference.
  - **Vendor materials under the vendor's price:** thread, dyes, vials and the like listed below what the vendor charges.
  - **Cheap materials:** anything your recipes use at 70% or less of its usual price (the 7-day average), when it saves at least 20 silver.
- **The shopper lists the deals under your shopping list,** with what each one is worth. Your list comes first, then the deals, best first.
- **One key buys them: Key Bindings > AddOns > Artisan Ledger > "Buy next".** Press it to search, press again to buy, press again to confirm. The live price is checked every time: a deal only buys what's still at or under its limit, and if the price jumped before you confirmed, it cancels instead of buying.
- **Why not fully automatic:** the game only lets an addon spend gold on the auction house when you press a key or click, one press per purchase. Buying with no press isn't possible for any addon (and doing it with outside tools gets accounts banned). The key makes it one press per step.
- Turn deals off under Options if you don't want them ("Find deals in each scan").

## What's new in 2.11.0: faster, and ranked by gold a day

- **Ranked by the gold a day it can bring, not just the margin.** "Best money now", what's worth learning and the side panel now multiply each craft's profit by what you can actually sell: a quarter of what sells on your AH each day (between one every four days and five a day), or one a day where there's no sales data yet, less if the market is slow or flooded. A 5g profit that sells twenty a day now beats a 20g profit nobody buys. Where the sales speed is known, the row shows "~Xg/day", and the recipe page's Market line says what's yours a day.
- **Soulbound materials no longer hide the profit.** Materials you can't buy or sell (Malleable Essence of Nature and any soulbound item) count as farmed: no gold cost, labelled "soulbound: farm it". Recipes like the Artisan's Tier pieces show a profit again instead of "?".
- **Faster.** Profit estimates are remembered until a price or recipe changes (or a minute passes), instead of being worked out again for every recipe on every refresh. With your 1,699 recipes that's about 25 ms saved on each refresh of the window, side panel and overview, which happen on every bag change and keystroke in search.

## What's new in 2.10.0: Artisan's Tier planner, ForeverDB sources, alts fixed

- **Artisan's Tier planner.** A **Tier** tab appears for Leatherworkers, Tailors and Blacksmiths. It lists every Guardians of Hyjal piece you can make, ready ones first, with your essence against what each needs (pattern + craft) and a one-word status (Craft, Buy + craft, the standing you still need, essence or materials short). Pick a piece for the plan: your standing against what the pattern needs, Malleable Essence of Nature you have / need, exactly what's still to get (essence from disenchanting Hyjal Summit and Barrow Deeps loot; other materials with the cost to buy them or where to farm them), and the wear limit (one piece, a second with the Rousing Seed Pod at Revered).
- **Recipe sources from ForeverDB.** Recipes with no known source went from about 460 to under 100 on your characters: the ledger now carries where each pattern comes from (vendors with coordinates, drops, quests, containers, trainers) from ForeverDB, the shared Forever database. The researched list still comes first; where ForeverDB knows another way, the tooltip adds it. 57 recipes whose materials don't exist in Forever are marked "Not in game".
- **Materials: where to find 114 more,** from ForeverDB (meats, fangs, venom sacs, mojo, Blood of the Mountain and the like), plus the 225+ fish (Mightfish, Redgill, Nightfin, Summer Bass, Darkclaw Lobster, Plated Armorfish).
- **Alts with the same first name no longer share one record.** Forever has no realm names and two-part names, so Rose Laine and Rose Elaine were both saved as "Rose" and overwrote each other. Characters are now kept apart by their character ID, and lists show the full name when the game gives it. Log in on each character once and open each profession once to fill them back in.

## What's new in 2.9.1: December 9 update

- **After a game update, the ledger tells you what to refresh.** Each profession remembers which game build it was read on; when the game updates, the bottom of the ledger says "Game updated: open Leatherworking to refresh" until you open it once. The December 8 hotfix made many reputation recipes cheaper to craft, so this matters now: open each crafting profession once and the costs and profits catch up.
- **Trade Authority (Merchant's Favor) reputation tip updated** for the December 8 hotfix: one-time writs (+175 / +225 / +300), "You're Hired!" (+3,000, 25 Favor) and "Special Deliveries" (+4,000, 30 Favor).

## What's new in 2.9: Forever data refresh (December 6)

- **Guardians of Hyjal: all 72 Artisan's Tier patterns** (Leatherworking, Tailoring, Blacksmithing) from Aisarra Nightmeadow in Mount Hyjal. They were listed as plain vendor patterns; they actually need Guardians of Hyjal reputation and cost Malleable Essence of Nature: 8 for the legs pattern (Friendly plus the quest "Friendly Advice"), 6 for the other slots (more reputation, then choose that slot's specialization). The essence comes from disenchanting Hyjal Summit and Barrow Deeps loot, so these open with the raids on December 9.
- **Barkskin Burrow** (new faction): Dala Fairmaw (21.0, 78.6, Mount Hyjal) sells Sweetpaw Jam (Friendly), Enchant Gloves - Lotus Claw and the Mooncloth Reagent Bag (Honored), and Alchemist's Stone (Exalted), for Deadwood Tribal Beads.
- **Kirin Tor and Earthen Ring:** how to gain reputation now includes the Unstable Magic motes.
- **Materials:** Forever's new ones (Marefoil, Demonsage, Death Lotus, Rosecap, Stranglevine, Torbernite, Fel Crystal, Fel Leather, Fel Hide, the Pristine leathers, Malleable Essence of Nature, Legionite Bar, Sulfuric Acid) and common ones that were missing (Deviate, Red Whelp, Worn Dragon and Heavy Scorpid scales, Incendicite, Lesser Bloodstone and Indurium ore, Swiftthistle, Wildvine, cured hides, bolts of cloth, all vendor dyes). Black Dye and Bleach are now known vendor goods.

## What's new in 2.8.1: what a recipe needs nearby

- **Next to the craft button, the recipe page shows what the recipe needs besides materials:** something to stand near (an anvil, a forge, a tanning rack), a tool to carry, or a place to be. Green when you have it, red "(not here)" when you don't, and it updates every second as you walk up to it. With the profession closed it shows what it needed last time, in grey.

## What's new in 2.8: craft in Blizzard's window, picked by the ledger

Forever blocks addons from crafting (it's a protected action there), so the ledger no longer tries:

- **Craft buttons select the recipe in Blizzard's crafting window** (with the game's own "open this recipe" call, so Blizzard's Create still works), and you press **Create** or **Create All** there. That's the recipe page's "Craft in Leatherworking", Level up's next step, and **Next** on the craft queue.
- **Profession closed?** The ledger's **Open** button opens it with the recipe already selected.
- **"Replace it" is gone.** Blizzard's window is never hidden any more (hiding it made it flash shut); the ledger panel docks beside it, without craft buttons of its own since Create is right there. Old settings switch to "Open beside it" by themselves.

## What's new in 2.7.2: crafting, the way Skillet does it on Forever

- **Craft buttons now craft the way Skillet does on Forever:** the recipe is selected in Blizzard's (hidden) crafting window first, then crafted with the same arguments Skillet uses.
- **If the game still won't craft, the ledger says why** (the game's red error text, a blocked action, or "nothing happened") instead of failing silently.

## What's new in 2.7.1: craft without opening the profession first

- **Open the profession from the ledger.** When a recipe's profession isn't open, **Open Leatherworking** (or whichever) takes the place of the craft buttons. One click opens it, the ledger becomes your crafting window, and you stay on the same recipe and filter, so the next click crafts. Same in Level up's next step. It's a secure button (the only way the game lets an addon open a profession) inside the ledger, never on Blizzard's window, and it doesn't change during combat.
- **Sales speed fixed.** Two scans an hour apart were scaled up to a whole day (an hour's drop looked like a day's x24). Old estimates are cleared and rebuilt from your next scans.

## What's new in 2.7: calmer look

- **Three kinds of buttons, so the eye goes to the right place:** professions and filters are tabs (just the name, underlined when picked); secondary buttons (More, Options, Farm, Clear, Add to shopping list, targets) are light outlines; only the ones that do something (Craft 1, Craft all, Craft next, the next-step Craft) are filled.
- **Section headers** are a soft wash with a hairline that fades to the right instead of solid bars, the number boxes are lighter, row stripes are fainter, and the footer no longer spells out the click hints (they're in each row's tooltip).

## What's new in 2.6: fewer clicks

- **Level up, one click a step.** Under the totals: "Next: 11x Bolt of Linen Cloth (30-39)" and a **Craft** button for as many as you can make now. When you skill past a step, the next one takes its place (or tells you to train, or to learn the recipe first).
- **Craft queue.** Recipes on your shopping list are your queue: **Craft next** (on the shopping list) crafts the next batch you can make in the open profession, one click per batch.
- **Send materials to your alts.** At the mailbox, a panel lists what your other characters still need (from their shopping lists) that you're carrying. **Send** fills the mail with the recipient and the stacks closest to what's needed; you press Send.

## What's new in 2.5: what sells, what pays, what moved

- **Does it sell?** Every full scan counts how many of each item are listed, and the drop between scans estimates how many sell a day. The recipe page and tooltips show it ("34 listed, ~6 sell a day"), flooded items are marked in the list, and **Best to craft now** ranks by profit you can actually sell, so flooded markets sink.
- **Patterns worth buying.** Scans spot patterns, plans and formulas on the AH for recipes you don't know. **Worth learning** and **To learn** show the price and how many crafts it takes to pay for itself. Shift-click to search for it.
- **Real profit.** "Auction successful" mail is read (once, however often you open the mailbox): the recipe page shows what your sales really brought in after the AH cut, and the real profit against what your crafts cost.
- **Price moves.** After a scan, big changes (30% or more) on things you craft or craft with are printed in chat and listed at the bottom of the ledger.
- **Cooldowns** on all your characters, at the bottom of the ledger when one is ready (hover for the list).

## What's new in 2.4.3: tidier material lists

- **Material rows are spread out evenly** (shopping list, Level up, a recipe's materials): name, have / need, price, a slot of its own for the Farm button, then where to get it. The Farm button used to sit on top of the price. The name column grows with the window.
- **Farm only shows for things you can farm.** Vendor goods (thread, dyes) and crafted materials no longer get one.

## What's new in 2.4.2: shift-click any item

- **Shift-click any item in the addon** (recipes, materials, the shopping list, the leveling route, the side panel, the classic window, the AH shopper, loot alerts) and, with the auction house open, its name goes into the AH search bar and the search runs. If you're typing in chat, the link goes into your message instead; otherwise it's linked in chat, like the rest of the game.

## What's new in 2.4.1: no more white buttons

- **Buttons, text boxes and boxes start out themed.** They used to stay plain white until you hovered them (or the classic window restyled them). Now they're styled the moment they're made and again whenever the theme changes.
- **Level up:** item names and farm spots fill in as soon as the game loads them (no more "item 14047"), the skill column fits "285-300", and where to learn a recipe sits on its own line under the recipe instead of being cut off.

## What's new in 2.4: leveling guide

**Level up** (last filter in the main window) gives the cheapest route from your skill to a level you pick (75, 150, 225 or 300), for every crafting profession:

- **The route, one line per step:** how many to craft, the skill range, what the materials cost, and where to learn the recipe if you don't know it yet (trainer, vendor, drop, reputation). Click a step for the full recipe. Training ranks show where you need them, with the character level they ask for.
- **Three numbers:** total crafts, the cost to buy everything (vendor and AH shown separately), and the cost if you farm what you can, with how much that saves.
- **Materials for the whole route,** less what's in your bags and bank and what earlier steps make: price and source, and where to farm each one (with a **Farm** button for a farm run). **Add to shopping list** adds everything you have to buy; farmable materials stay off unless you click one.

Routes come from wowforever.be's Forever 1.60.1 data and are priced with your own scans.

## What's new in 2.3

- **Craft all works.** Since patch 10.0 (which Forever is built on), recipe info no longer says how many you can make, so the ledger always thought the answer was zero. It now asks the game with `GetCraftableCount`, the way Skillet does.
- **The ledger can be your crafting window.** Open a profession and the ledger opens on it while Blizzard's window stays hidden (the same method Skillet uses on Forever). Pick a recipe and press Craft 1, Craft all or Enchant. Closing the ledger closes the profession. **Blizzard window** (top right) brings the normal window back for one visit; Options > Crafting switches between *Replace it*, *Open beside it* and *Don't open it*.
- **Automatic auction scans.** The ledger scans when you open the auction house (once per 15 minutes, never while the Sell tab is open, which is what tripped Blizzard's Sell-tab error). StealthCombatUI reads these prices through the 2.2 API. An older StealthCombatUI that still scans by itself shares the 15 minutes instead of fighting over them: whichever asks first, the ledger reads that scan, and its prices fill any gaps.
## What's new in 2.2.0: works with StealthCombatUI

- **One auction house scanner.** Other addons can now ask Artisan Ledger for prices (see `API.lua`). StealthCombatUI uses this: with Artisan Ledger installed it stops its own scans and its tooltip price line, so the two no longer fight over the one full scan the game allows every 15 minutes.
- **Restock lines on your shopping list.** Items StealthCombatUI's restock wants that vendors don't sell appear on the shopping list as "for StealthCombatUI restock", so the auction house shopper buys them too. They're kept apart from the items you add yourself.
- **Pickpocketing and lockboxes in the Gold tab.** Money from them now has its own lines instead of counting as loot.

## What's new in 2.1.2: loot alerts only for real loot

- **Loot alerts no longer fire on gear swaps.** They used to watch your bags, so gear going back into your bags (from StealthCombatUI's Wardrobe or by hand), the bank or mail looked like new loot. They now come only from the game's own loot messages: "You receive loot" for drops, plus "You receive item" for quest rewards and opened containers, except at vendors, the auction house, mail and trade, where that message means a purchase.

## What's new in 2.1.1

- **Poisons are removed from the addon entirely.** The Poisons window is never scanned, poison crafts aren't booked, poisons and their reagents are never priced or recorded at the auction house or vendors, and their tooltips get no ledger lines. Anything older versions saved about poisons (the profession, its recipes, past crafts and their totals, prices, shopping-list entries) is deleted when you log in.

## What's new in 2.1: alt tracking, and poisons count again

- **Characters are stored like an alt tracker.** All your characters live in one account-wide database, keyed by realm and name, and each one's data stays separate. When you log in, older saved copies of the same character are merged into one record.
- **A snapshot of each character** is refreshed while you play them: level, gold, zone, bags, bank and professions.
- **From any character you can see all of them:**
  - **Item tooltips:** how many each character has, split into bags and bank.
  - **Shopping list:** notes how many your alts have, so you can mail instead of buy.
  - **Recipes:** "also known by Rose Elaine". In "Worth learning", a recipe one of your alts already knows says so.
  - **More > Your characters:** levels, gold (with the total), professions and when you last played each. Click a character to open their ledger, or right-click to forget them.

## What's new in 2.0.1: fixes

- **No more duplicate professions.** The game can report a profession under two different IDs, depending on timing, and each was saved separately. Each profession now has one fixed ID, and the copies already saved are merged, keeping every recipe.
- **Other characters' professions are cleaned up.** A few seconds after login, each character's professions are checked against the game's own list, and any profession the character doesn't have (for example a mage's Tailoring) is removed. Cooking, First Aid, Fishing and Poisons are never removed this way. You can also right-click a profession button in the main window to remove it by hand.

## What's new in 2.0: the remodel

- **New main window** (minimap button, or the addon list):
  - **Left:** your recipes, with filters for Profitable, All known, To learn and Short on materials. Profession buttons and a search box sit along the top; the search matches recipes and materials.
  - **Right:** an overview with "Best to craft now", "Worth learning" (with where to learn each) and your shopping list. Click any recipe and the right side shows everything about it:
    - cost, sell price, profit and how many you can make;
    - each material with have/need, price, where to get it and a Farm button;
    - the full sum;
    - Craft 1, Craft all, and **Add to shopping list** with a quantity.
  - **More...** opens everything else: crafts log, gold, bag values, price history, reputation recipes, leveling route, materials and farming.
- **Side panel beside your profession window.** It follows the recipe you click in Blizzard's list and shows its cost, profit and materials, with Craft and + List buttons. It also shows your best crafts, recipes worth learning and your shopping list. It never changes Blizzard's window.
- **Shopping list:**
  - Add recipes (with a count) or materials.
  - It counts what you already have in your bags and bank, and updates "still to buy" as you buy, loot, mail or craft. Crafting a listed recipe counts it down.
- **Auction house shopper.** When you open the auction house with things to buy, a panel opens beside it.
  - It searches the first item and shows the price for exactly the amount you're missing, using the cheapest listings.
  - **Buy** asks the auction house for the exact current total, then **Confirm** buys it.
  - It warns you if that's more than you usually pay, or if fewer are for sale than you need.
  - Once you have enough, it moves on to the next item by itself. Skip, Search again, or click any item on the list to shop for it.

## What's new in 1.11.2: the ledger leaves your profession window alone

- **The ledger and Blizzard's crafting window are now independent.** When you open a profession, the ledger opens beside it, like it used to. That's all it does.
  - It never hides, shrinks, moves or closes Blizzard's window.
  - It never puts anything on top of it.
  - Closing the ledger leaves your profession open.
  - You craft in Blizzard's window as normal. The ledger's craft bar also works while that window is open.
- **The "Replace" crafting-window option is gone.** If you had it on, it switches to "Open beside it". The other option, "Don't open it", keeps the ledger from opening with your professions.
- **The invisible "Open profession" button is gone.** The craft bar now just says which profession to open from your spellbook.

## What's new in 1.11.1: fix

- **Fixed: the profession window could blink open and shut.** The invisible button behind the craft bar's Open button could be left sitting over Blizzard's crafting window. Clicking there cast the profession again and closed it. That button now gets out of the way the moment any profession window opens, follows the ledger when it moves or docks, and never shows while a profession is open.
- **Safer "Replace" mode.** Blizzard's window is only hidden once the ledger has actually opened. If the ledger can't open, you keep the normal window and a message in chat says why.

## What's new in 1.11: Best to make

- **A new tab, Best to make,** shows what the character you're playing can make for profit. It never shows an alt you're looking at. Only recipes you know that make money at today's prices are listed; poisons are left out.
- **Columns:** how many you can make with your bags and bank, profit per craft, and margin (profit for what you spend).
- **Three views:**
  - **Most profit:** biggest earners first.
  - **Ready now:** only what you have the materials for, ranked by the total if you make them all.
  - **Best margin:** most profit for the gold you spend.
- **The footer** shows the total if you made everything you can.
- **The tooltip** shows the full sum and how many listings the auction house had. Few listings means it may sell slowly or the price is one seller's guess.
- **Click a recipe** to get it ready in the craft bar.

## What's new in 1.10.1: fixes

- **Opening your profession works again.** Pick a recipe, and the craft bar's **Open <profession>** button opens the window on that recipe; then press Craft. The game only allows this from a real click on a special secure button, so the button sits over the craft bar. It steps aside during combat, when the game doesn't allow it anyway.
- **More accurate material costs.** Auction searches now use the same "market" price as the full scan: the price at the cheapest 20% of what's listed. One cheap single no longer makes a whole stack look cheap.
- **Materials you make yourself have a cost.** Bolts, cured hides, bars and the like are costed at what it costs you to craft them, or the auction price if that's cheaper.
- **See the whole sum.** Recipe tooltips list each material with where its price comes from (auction and how old, vendor, "if you craft it", or your own price), then the total cost, what it sells for (after the AH cut) and the profit. If a number looks wrong, you can see exactly which price causes it, and right-click to set your own.

## What's new in 1.10: farm runs and routes

- **Start farming any material.** Open it under Materials > By material and click **[ Start farming this ]**.
- **A farm bar appears** showing what you've looted, items per hour and gold per hour (at auction prices). Drag it anywhere.
- **The ledger learns the spots.** Every time you gather or skin a crafting material, it remembers where.
- **Best loop.** With two or more known spots on your map, it plans the shortest loop through them and re-plans when you find a new one. Spots it hasn't seen in a while stay on the loop, because nodes respawn at random among their spawn points.
- **On the world map,** the loop is drawn as dots and lines, with the next spot in green.
- **An arrow on the farm bar** points to the next spot and shows the distance in yards. It moves on by itself when you get there or loot nearby. **Skip** jumps a spot and **Replan** starts from where you stand.
- **Your real rates.** Stopping a run saves items per hour per zone. The material's details then show "Your best farms" (once a zone has 5 minutes of farming) and which maps have routes ready.
- **GatherMate2.** If it's installed, its known herb and ore nodes are added to the loop straight away.
- **Limits:** directions don't work inside instances, because the game hides your position there. Routes are per map.

## What's new in 1.9

- **A new Materials area**, with two views:
  - **By material:** every material your recipes use, grouped by type (leather, cloth, herbs, ore and gems, bars, elemental, enchanting, vendor supplies). Each line shows how many you have (bags and bank), the price each and how to get it.
    - Click a material to see where to farm it and what level of mobs to hunt, the zones you've personally looted it in most, and which recipes use it.
    - Search matches zones too, so typing "Feralas" lists everything you can farm there.
  - **By recipe:** each recipe opens to show its materials, with have and need counts and how to get each one. Click a material to jump to its farming details.
- **The ledger learns where you farm.** Every time you loot a crafting material, it notes the zone, and the busiest zones show first.
- **Forever's new materials are covered:** Heavy Thorium Ore (Mount Hyjal), Pyrite, Bauxite, Pitchblende, Frilled Lichen, Azerothium and Heavy Thorium Bars, and the Cerulean, Magenta and Viridian dyes.
- **Rogue poisons are left out** of profit lists, craft totals and skill-up tips. Pick Poisons in the profession menu to see them, or turn them back on in Options > Crafting.
- **Updated recipe sources** from Wowhead's WoW Forever guides (patch 1.60.1):
  - Tailoring: about 100 vendor and drop sources, including the Mount Hyjal, Zephras Isle and Scarlet Enclave patterns and the early-dungeon Filigreed sets.
  - Alchemy: Forever's dropped elixir and potion recipes.

## What's new in 1.8.1

- **Easier-to-read item tooltips.** All of the ledger's lines now sit in one block:
  - The best choice comes first, with a check mark and in green.
  - The other choices follow on their own lines, with amounts lined up on the right.
  - Prices you've seen show underneath in a quieter grey, with short ages like "9h ago".

## What's new in 1.8: easier to use

- **Four areas instead of eight tabs.**

  | Area | Views |
  |---|---|
  | Professions | Known, To learn, Level up |
  | Money | Crafts, Gold |
  | Items | Bags, Prices |
  | Reputation | Mine, Buyable, All |

  Switch views with the buttons beside the search box.
- **Menus instead of cycling buttons.** Character, profession and gold period are menus that show everything at once, with each profession's skill.
- **It remembers your place.** Each character reopens on its last view, profession, sort order, scroll position and folded sections.
- **Crafting is deliberate.** Clicking a recipe gets it ready in a craft bar at the bottom. The bar has a quantity box, Max and a Craft button, and tells you how many you can make, including what's in your bank. Batches whose materials cost more than 5 gold ask first; you can change the limit in Options.
- **Grouped craft log.** Repeated crafts become one row ("Nightscape Cloak x10"). Click it to see each craft.
- **A shopping list in Level up.** It lists every material the rest of the route needs, minus what earlier steps make and what's in your bags and bank. With the auction house open, click a material to search for it.
- **Bank counting.** Visit your bank once and the ledger remembers what's there.
- **Getting started.** A checklist shows until you're set up: open your professions, scan the AH, visit a vendor, craft something. The **?** button brings it back, along with every mouse shortcut.
- **A hint line under the list** says what the row under your mouse responds to.
- **Every dash explained.** Tooltips say why a price is missing and how to fix it. Old prices fade.
- **Price freshness** shows in the footer: fresh, a few days old, or time to rescan.
- **Empty search results help you on.** If nothing matches, the ledger says which other views have matches, with a button to jump there.
- **Coin icons and short numbers.** Large sums drop the copper.
- **Accessibility options:** a colorblind-friendly blue and orange option, and four text sizes.
- **Resizable window.** Drag the bottom-right corner. More rows appear as it grows.
- **Mini bar.** The **_** button shrinks the ledger to a small bar showing your session profit and your next cheap skill-up.
- **Loot alerts:** click to dismiss, Shift-drag to move.
- **Options in three sections:** Look and feel, Crafting, Prices and data.

## What's new in 1.7.1

- **Painted backgrounds** for the Alliance styles: Night Elf, Human, Dwarf, Gnome and High Order.
  - Each painting keeps its real shape. The window crops it instead of squashing it.
  - The animations follow the painted lights: lamps flicker, the forge channels glow, the moon and the sun get a soft halo.
- The search box and the footer now sit on darker backing, so text stays readable over bright art.
- The Horde styles still use the old generated art for now.

## What's new in 1.7

- **Level tab: the cheapest way to 300.** Pick a profession with the profession button and the tab shows two lists:
  - **Cheapest skill-ups right now.** These are your known recipes that still give points. Each recipe uses its real colour from your last scan: orange always gives a point, yellow usually does, green sometimes does. The list is ranked by what each point is expected to cost at your prices.
  - **Route to 300.** This is a step-by-step route from your current skill, with craft counts and the cost of each step. It also shows when to train Journeyman, Expert and Artisan, and the total to 300 appears in the footer. The routes were computed by wowforever.be from Forever's own game data (build 1.60.1). They cover all eight crafting and secondary professions with routes: Leatherworking, Blacksmithing, Tailoring, Enchanting, Alchemy, Engineering, Cooking and First Aid. Steps whose recipe you haven't learned yet are marked, and their tooltip says where to get the recipe.
  - Left-click a row to craft it, or Alt-click to craft all you can.
- New option: the plan can subtract what you can sell the crafts for (on by default), or count reagents only.

## What's new in 1.6
- **Each character is separate.** Characters are now keyed by the game's permanent character ID. Older versions could merge characters into one shared "Player" slot when Forever's API hid the name; those mixed slots are removed on first login, so open each profession window once to rescan.
  - A **character switcher** in the toolbar lets you browse any of your characters' recipes, crafts and gold. It always starts on the character you're playing.
  - Your craft log moves into your character's own record.
- **Gold tab:** money earned and spent per character, by where it happened:
  - vendors (including repairs), auction house buyouts and deposits, auction sales collected from mail, other mail
  - trainers, loot, quests, flight paths, trades and other
  - View it for this session, today, the last 7 days or all time.
- **Bags tab:** every sellable item in your bags with its vendor, auction (after the cut) and expected disenchant value. The best choice is in green.
  - Hover an item for the disenchant odds and material prices.
  - The footer shows what your bags are worth at the best value.
- **Disenchant values** follow Forever's tables, keyed to the required level on the tooltip. Green armor gives mostly dust and weapons mostly essence. Blues give a shard, with a small Nexus Crystal chance at high level. Epics give a shard, or a Nexus Crystal above level 50.
  - Values use auction prices for the materials, after the cut.
  - Material prices join price history, so the Market tab charts them.
- **Every item tooltip** shows a "Best:" line comparing vendor, auction and disenchant.
- **Loot alerts:** when a green or better item lands in your bags, a popup shows what it's worth each way, with the best option highlighted.
  - It stays quiet at vendors, the AH, mail, banks, trades and while crafting.
  - You can turn it off in Options.
- **Full AH price list:** every full scan already saves the current price of every item on the auction house, which powers all of the above.
- **Crafting window** setting (Options > Crafting window):
  - **Separate:** works as before.
  - **Dock beside (default):** the ledger opens on Recipe Profits beside your profession window and closes with it.
  - **Replace (beta):** Blizzard's window stays open (the game needs it for crafting) but is shrunk out of sight, and you craft from the ledger. Enchants bring Blizzard's window back because they need a target item. Closing the ledger ends the crafting session.

## What's new in 1.5
- **Where every recipe comes from:** a built-in database of 1,252 recipe sources across Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Leatherworking and Tailoring:
  - Trainers.
  - Vendors, with name, zone, faction and limited stock.
  - Drops, with mob, zone and drop chance.
  - Quests, with the quest name.
  - Starting recipes.
  - Together with the 483 reputation recipes, that's about 1,735 recipes. Researched Nov 21, 2026 from wow.gg and the Warcraft Wiki.
  - Order of trust: reputation data, then trainers you've visited, then the game's own text, then this database.
  - Recipes no public site documents yet show **Unknown** instead of a guess.
- **Click to craft:** in Recipe Profits, left-click a recipe to craft one, or alt-click to craft as many as your bags allow.
  - Rows show how many you can make right now.
  - If the profession window is closed, the first click opens it.
  - Enchants need a target item, so they stay in Blizzard's window.
- **Footer:** session totals on the left and AH status on the right no longer overlap.

## What's new in 1.4
- **Ctrl-click to preview:** ctrl-click any wearable item in any tab to try it on your character in the game's dressing room. It uses the game's own preview key, so it follows your settings if you changed it.
- **Sort any column:** click a header to sort high to low, again for low to high, and a third time to return to the tab's default order. An arrow shows the sorted column, and each tab remembers its own sort.
- **Price history:**
  - Every time you scan the auction house or search for an item there, the ledger saves that day's lowest market price. It does this for the reagents and products of your recipes and for items you've priced yourself, keeping 120 days.
  - The new **Market** tab shows each item's current price, 7-day average and percent change, with the biggest movers first.
  - Click an item for a price chart: 7, 30 or 90 days, with a hover readout and an average line.
  - Item tooltips show the 7-day average and the change.
- **Vendor reagents are priced at the vendor:**
  - Thread, dyes, vials, flux, spices, salt, rods and stock always use the vendor price, never the auction house.
  - The exact price is recorded when you open the vendor. Until then it's estimated at 4× the item's sell price and marked *vendor (est.)*.
  - Anything else you see on a vendor counts as a vendor item from then on.
- **No more duplicate recipes:** Forever's hidden "rank" entries and leftover copies of reworked recipes are merged, keeping the copy with real data. An unlearned twin of a recipe you already know is hidden.
- **"Learn from" column in Unlearned:**
  - Reputation recipes show the faction standing.
  - Trainer recipes are recorded when you visit a trainer, with the trainer's name, zone, cost and skill.
  - Vendor, drop and quest come from the game's own text.
  - Recipes with no listed source show **Trainer?** until a trainer visit confirms it.

## What's new in 1.3.1
- **Fixed** the bright glow around the window edges. The pulse overlays now only exist while a pulse is playing.
- **Cleaner layout:**
  - Everything sits on one margin grid, and nothing is under the corner ornaments.
  - Full-width tabs, with themed Options and close buttons inside the title band.
  - A themed search box.
  - Column headers that line up exactly with the rows.
  - A single footer line.
- A dash (—) now marks a price that isn't known yet, instead of "?" or "0c".

## What's new in 1.3
- **Fixed:** "ArtisanLedger has been blocked from an action only available to the Blizzard UI". The addon no longer writes to Blizzard's popup table or closes Blizzard's settings panel. It uses its own confirmation dialog instead.
- **Options window** is now two columns and sizes itself to fit, so nothing overlaps.
- **HD graphics:**
  - Every race background is repainted at 2048×1024 with lighting, depth layers, glow and fine texture.
  - New metal, wood and bone corner ornaments for each race.
  - Bevelled window edges, glassy buttons and sliders that fill.
  - Particles at double resolution.
- **Calmer lighting:** no more full-window flashes. Orc drums and losses pulse softly along the window edge, and Windshaper lightning flickers in the distant clouds.

## Install
1. Unzip so that the folder sits here: `World of Warcraft\_forever_\Interface\AddOns\ArtisanLedger\`
2. Restart the game, or log out to the character screen. New addons need a full client restart before WoW will load them.
3. If the addon list says *out of date*, run `/run print(select(4, GetBuildInfo()))` in game and put that number on the `## Interface:` line of `ArtisanLedger.toc`. It ships with 16001.

## Opening it (no slash commands needed)
- **Minimap button:** left-click opens the ledger, right-click opens Options, drag moves it around the minimap. Its ring is your race's colour and pulses when a craft makes a profit. Hover it for session and all-time profit and your Merchant's Favor.
- **Options button** in the ledger's title bar.
- **Game settings:** Options → AddOns → Artisan Ledger has buttons for the ledger, the options, and bringing a hidden minimap button back.
- **Addon compartment** (the addon list button by the minimap, if your UI has it): left-click for the ledger, right-click for options.

## Options window
- **Window style:** pick any race's look, or *Auto* to use your own race.
- **Animations:** Full, Low or Off. A slider sets the ledger window size.
- **Profit tracking:** turn the chat report on or off, set the auction house cut, and choose when auction prices count as old.
- **Minimap button:** show or hide it, and lock its position.
- **Prices and data:**
  - Open the price editor.
  - Run a full auction house scan (when the AH is open).
  - Clear craft history, or forget recorded prices. Both ask you to confirm first.

## Setting your own prices
Right-click any row in the ledger, or drag an item from your bags onto the slot in **Edit my item prices**, then type gold, silver and copper. Your price beats auction and vendor prices everywhere. **Use market price** removes it.

For enchants and other crafts that make no item, right-click them in the Craft Log and enter what you charge for the service.

## First run
1. **Open each of your profession windows once.** This lets the ledger read your learned and unlearned recipes and their reagents.
2. **Visit the auction house** and click **Scan Auction House** at the bottom of the ledger, or type `/al scan`. This prices every item on the AH. Blizzard only allows one full scan every 15 minutes per account.
3. **Visit the vendors** that sell your thread, vials and flux. Their prices are recorded automatically.

## Where prices come from
| Price | Source |
|---|---|
| Reagent cost | Your manual price if you set one. Otherwise the cheaper of the vendor price and the auction price. |
| Crafted item value | Your manual price if you set one. Otherwise the better of the AH price minus the 5% cut and the vendor sell price. Bind-on-pickup items only use the vendor sell price. |
| Auction price | A full scan records the price at the cheapest 20% of listed quantity, which ignores single lowball listings. Any item you search for in the normal AH window is also recorded. |

Auction prices older than 7 days are marked with `~`.

## What you see
- **After every craft**, a chat line shows cost, value and profit or loss. The cost is locked in at the moment you craft. The value uses the real yield, so extra items from procs are counted.
- **Craft Log tab:** every craft you've made, newest first, with session and all-time totals.
- **Recipe Profits tab:** every recipe you know, sorted by profit per craft. Hover a row to see each reagent's cost and your own track record for that recipe.
- **Unlearned tab:** every recipe you don't know yet, with where it comes from (trainer, vendor or drop) and what it would earn if you learned it.
- **A small panel under the profession window** shows the profit of the selected recipe before you craft it.

## Rep Recipes tab
The ledger has a built-in list of 483 reputation recipes, so every one shows up even if the game hides recipes you can't buy yet. Each row shows the standing needed, the price and your status:

- **Buy now**: you have the standing and can afford it. A yellow `(skill N)` means you can buy it now but can't learn it until skill N.
- **N rep**: how much reputation you still need. This counts kills and turn-ins exactly. **Not met yet** means you haven't discovered the faction.
- **N Favor** / a gold amount: how much more Merchant's Favor or gold you need.
- **Known**: you already have it.

Hover a row to see the vendor and location, how to earn the reputation, your current standing, your Merchant's Favor, and the profit per craft once learned. The filter button switches between *My professions*, *Buyable now* and *Everything*. Unlearned recipes in the Unlearned tab also show their reputation details.

| Source | Recipes |
|---|---|
| Merchant's Favor: Azeroth Commerce Authority (A) / Durotar Supply and Logistics (H), all 7 professions plus Certifications | 316 |
| Nightclaw Druids (Zephras Isle) | 48 |
| Cenarion Circle, including the new Forever sets | 36 |
| Thorium Brotherhood | 31 |
| Timbermaw Hold, including the new Revered plans | 14 |
| Gelkis / Magram centaurs (Carved Centaur Totems) | 12 |
| Argent Dawn | 10 |
| Kirin Tor (A, Azure) / Earthen Ring (H, Cloudy) | 8 + 8 |

Data was collected from community sites on Nov 21, 2026. Blizzard doesn't publish an official list. Where a site didn't confirm a value, the tooltip shows `?` or "see vendor" instead of a guess. Thorium Brotherhood skill levels are the Classic values and say so.

**Known gaps:**
- Kirin Tor and Earthen Ring prices.
- Skill levels for the centaur recipes, and which centaur recipes cost 15 vs 60 totems.
- Skill levels for a few Cenarion recipes.
- The Forever skill and price for *Enchant Shield - Law of Nature*.
- The new factions (Guardians of Hyjal, Barkskin Burrow, Powderfuse, Bolder'ok Clan, Brotherhood of the Horse) have no recipe rewards reported so far.

## Animations
Each race has an entrance animation when the window opens and a looping background effect while it's open:

| Race | Entrance | Background |
|---|---|---|
| Human | Unrolls like a scroll | Golden motes, a light glint sweeping the title |
| Dwarf | Slams down like on an anvil | Forge embers rising, pulsing forge glow |
| Night Elf | Fades in under moonlight | Twinkling stars, wisps, shooting stars |
| Gnome | Rides in on a conveyor | Spinning copper gears, blinking lights, steam |
| Orc | Stamped down with a shake | Red embers, war-drum double beats that pulse the background |
| Undead | Materialises from fog | Drifting green and purple mist, apothecary bubbles |
| Tauren | Rises from the earth | Falling autumn leaves, the totem faces lighting up one by one |
| Troll | Swings down on vines | Rising spirit wisps, glowing tiki eyes, voodoo bursts |
| Skyborne (High Order) | Floats down from the sky | Drifting clouds, golden sun pulse and motes |
| Skyborne (Windshaper) | Blown in on a gust | Wind streaks, spinning convergence swirls, lightning flashes |

Every booked craft also plays a flourish: the profit floats up with a burst of sparkles in your race's colour and a coin sound. A loss shows a red flash instead.

`/al anim low` thins the effects out; `/al anim off` turns them off.

## Slash commands (optional)
Everything above can be done with the mouse. The commands are still there if you like typing:
```
/al                      open or close the ledger
/al scan                 full AH scan (AH open, 15 min cooldown)
/al price <item> 1g20s   set your own price (shift-click the item), or "clear"
/al service 50s          value of your last enchant or other no-item craft
/al cut 5                auction house cut in percent
/al theme orc            try another race's style; "auto" = your race
/al chat                 turn the per-craft chat line on or off
/al anim full|low|off    race animations
/al reset log            clear this character's craft history
```
Themes: human, dwarf, night elf, gnome, orc, undead, tauren, troll, and Skyborne. Skyborne has a gold sky style for the High Order (Alliance) and a storm style for the Windshapers (Horde).

### For the developer: releasing

Just push to `main`. Any push that changes the addon publishes a new release by itself and bumps the last number of `## Version:` (for example 2.3.0 to 2.3.1); change the version yourself for bigger jumps. Pushes that only touch the README, tests or tools release nothing, and `[skip release]` in a commit message holds that push back. GitHub Desktop users get it on their next Pull.

## License

Artisan Ledger is free software under the GNU General Public License v3.0 (see `LICENSE`). `ForeverDBData.lua` is generated from [ForeverDB](https://github.com/foreverfraddons/forever-db), also GPL-3.0, which merges QuestieDB, VMaNGOS, cMaNGOS, pfQuest, AllTheThings, LegacyForever and players' in-game recordings.

## Code checks

Every push runs `.github/workflows/checks.yml`: `python3 dev/checks/lua51_check.py .` (nothing newer than the game's Lua 5.1), `luacheck .` (unused variables and functions; settings in `.luacheckrc`) and `python3 dev/checks/dead_exports.py . dev` (functions shared between files that nothing calls). These files are copies: the one copy lives in StealthCombatUI's `shared/` folder, and `shared/sync.py` updates them here.
