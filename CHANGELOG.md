# Changelog

Versions follow [Semantic Versioning](https://semver.org): MAJOR.MINOR.PATCH.

## 0.7.0

- **Farming routes.** Ride your loop once while Herb Scout records it, and it's drawn on the minimap and the world map, along the way you actually rode. Pick a herb and its GatherMate2 nodes are ringed: gold on the route, grey off it. New nodes near the route join by themselves. With the Routes addon installed, that draws the line. Click **Routes** on the herb list, or `/herbscout route`.

- **Value per hour in Zones.** Two new columns: how many nodes an hour you find in each zone, and what that's worth, so a zone full of cheaper nodes can beat one with a few good ones. They come from your own farming, after 10 minutes in a zone, and start from the sessions in your history. Click **Avg node** or **Per hour** to sort. How many nodes are known in a zone is now in its tooltip.

## 0.6.4

- The README links to Herb Scout on CurseForge. Nothing changes in the game.

## 0.6.3

- Herb Scout has its own icon, in the addon list, on its windows and on the minimap button.
- **Mount Hyjal shows up.** Herb Scout took it for Kalimdor; now it finds Hyjal's map by name, with GatherMate2's nodes there. What you picked there before counts for it too.
- The **Sells** column shows only when there are sales records to fill it.

## 0.6.2

- **Demonsage and Marefoil**, the herbs WoW Forever added in Mount Hyjal (300 Herbalism), are now on the list, with their node tooltips, prices and ranks. Mount Hyjal is a zone like the others.
- A zone Herb Scout doesn't know is added when you pick a herb in it; before, picks there counted for the whole continent.
- A herb node without a price says "no price yet" instead of nothing.

## 0.6.1

- Item icons show again instead of red question marks: they no longer depend on the game's older item functions, as in Auction Ledger.
- The same goes for counting the herbs in your bags and bank, so what they're worth can't be left empty for that reason.

## 0.6.0

- **Price graph.** Click a herb's trend (or `/herbscout price <herb>`) to see what's behind it: a bar for each day with the cheapest listing on the auction house, pale up to the highest it was that day, and a white line at the usual price the trend compares with. Hover a bar for its price, how many were up, and the change from the day before.
- **By hour** too: the last 24 hours. Auctionator keeps only days, so Herb Scout notes the hours itself each time Auctionator records a price. It starts empty and has a bar for each hour you scanned.
- Hovering a trend says in words what it compares.
- A herb's tooltip gives each secondary's price as well as what it adds to an average node ("1 in 63 nodes, 9g 99s each, adds 15s 86c a node"), instead of only the second as its "worth".
- **Black Lotus is never a skip**: it's always first and green, whatever its price and even without one. The other herbs in its zones are now judged against the best ordinary herb there; before, a lotus made every one of them a skip.

## 0.5.0

- **New layout, to match Quest Mob Tracker's.** Both windows have an icon and a large title, four slim one-line tiles (hover one for more), a card with a coloured edge, then the table.
- Herb list: the title is the zone you're in. The tiles give what an average node here is worth, how the zone ranks for you, your Herbalism, and what the herbs you carry are worth. The card names the best herb here (the best zone in Zones, the herb worth the most in All). Here, All and Zones are under the card.
- Session panel: herbs, nodes, value and gold per hour in the tiles, the latest find in the card, and your Herbalism as a bar along the bottom with this session's gain in green. The list and the history scroll.
- Money shows as coloured g, s and c instead of coin icons, and nothing shows as "-".
- The size and background start at Quest Mob Tracker's (0.85 and 0.60) unless you've changed them.

## 0.4.0

- **Farming session panel.** What this run has given you: herbs gathered, gold per hour, the run's value, nodes picked, Herbalism gained, the latest find (the rarest thing the last node gave), and every item with its count and value. It opens by itself when you pick a herb (a setting turns that off), or with **Session** on the herb list, Shift-click on the minimap button, or `/herbscout session`.
- Time counts while you farm: up to 5 minutes between two nodes counts in full, a longer break only 30 seconds, so a trip to town doesn't drag down your gold per hour. After 30 minutes without a node the next one starts a new session; **New session** (or `/herbscout session new`) starts one at once.
- **History**: your last 30 sessions, each with its time, nodes and value; hover one for its zones, Herbalism gained, per hour and items.

## 0.3.0

- **Secondaries.** Everything a herb node gives you is learned, not just Swiftthistle and Wildvine: a Black Lotus out of another node, the herbs WoW Forever added (Stranglevine, Rosecap...), anything. Each counts in what that herb's node is worth, at its auction house price. A secondary you've had counts over at least 20 nodes, so one lucky drop in your first few nodes doesn't count as one in every node. The list shows the icons of a herb's most valuable secondaries after its name; its tooltip lists them all, with how often they come and what they add to a node.
- **What your herbs are worth.** Under the list, the value of every herb and secondary in your bags and bank; hover it for each one. A herb's tooltip gives its own, and the minimap tooltip the total. `/herbscout bags` prints it all.
- The setting "Count extras in a node" is now "Count secondaries".

## 0.2.1

- Fixed the node tooltip flashing and going away. The line is now added from the game's own tooltip post-call for world objects, and right after GatherMate2's pins and the minimap set their text, and Herb Scout never shows the tooltip itself.

## 0.2.0

- **Here**, the new first view: the herbs you can pick in the zone you're in, best node first. Green: go for it. Grey: skip. Each herb's share of the zone's known nodes, what an average node here is worth, and the best herb. Shift-click a herb for waypoints to its nodes here.
- **Zones**: every zone by what an average node there is worth to you, with its best herb and the nodes known. Click one for its herbs.
- Herb node tooltips, in the world and on the minimap, say what the node is worth and how it ranks in the zone ("best here: 49s a node, #1 of 4 here"). Two nodes under the cursor get a line each. On by default; a setting turns it off.
- The trend compares the price with the median of the earlier days, so one odd day no longer swings it.
- Money in the columns is shorter (gold and silver, or silver and copper), so Per node no longer wraps. The window is a little wider.
- `/herbscout here`, `all` and `zones`. The minimap tooltip adds the best herb in your zone.

## 0.1.0

- First version. A list of every herb with its Herbalism skill, Auctionator price, 14-day trend, what a node is worth, how well it sells for you (from Auction Ledger) and how many you have. Sorted by what a node is worth, so the best herb to farm is at the top.
- Click a herb for the zones it grows in: the ones you've picked it in and the ones GatherMate2 has nodes in first, then a starting list, each with its level range. Click a zone to open its map, Shift-click for TomTom waypoints to the nodes.
- Learns the herbs per node, and the extras (Swiftthistle, Wildvine), from what you pick.
- A Scan button searches the auction house for every herb with Auctionator.
- `/herbscout` (`/herbs`) with `top`, `find`, `scan`, `config`, `forget` and `debug`, and a minimap button whose tooltip lists the five best herbs to farm now.
