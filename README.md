# Herb Scout

A WoW Forever addon that tells you which herbs are worth farming right now, which to pick first in the zone you're in, and where to go for the best ones.

## Install

Install it from [CurseForge](https://www.curseforge.com/wow/addons/herb-scout), or copy this folder to `World of Warcraft\_forever_\Interface\AddOns\HerbScout\`.

Every other addon it reads is optional, but the more you have, the more it can tell you:

- **Auctionator** (strongly recommended): the auction house prices. Without it there are no prices, only where herbs grow.
- **GatherMate2**: the herb nodes on your map, by zone, waypoints to them, and the ones along your farming routes.
- **Routes**: draws your recorded farming routes on the maps. Without it, Herb Scout draws them itself.
- **TomTom**: a waypoint on every node GatherMate2 knows in a zone.

## In the field

Herb Scout opens on **Here**: the herbs you can pick in the zone you're in, best node first.

- The **card** names the best herb here, with what a node of it is worth and its share of the nodes.
- A herb's name says whether to stop for it, by what a node is worth against the best one here. **Green**: go for it (at least 60% of the best). **White**: worth it if it's on your way. **Grey**: skip it (less than a quarter of the best). Black Lotus is always first and green, and the others are judged against the best ordinary herb.
- **Nodes** is each herb's share of the nodes known in this zone (GatherMate2's, plus the ones you picked).
- The **tiles** give what an average node here is worth, how the zone ranks among all of them for you, your Herbalism, and what the herbs you carry are worth. Hover one for more.
- Shift-click a herb for TomTom waypoints to its nodes in this zone.

**Node tooltips.** Hover a herb in the world, or on the minimap, and its tooltip says what the node is worth and how it ranks here, e.g. "best here: 49s a node, #1 of 4 here". Where the minimap shows two nodes at once, each gets its own line, so you can see at a glance which to pick first. It works on GatherMate2's world map pins too, for the zone the map shows. Turn it off in the settings.

The minimap button's tooltip lists the five best herbs to farm now, and the best one in your zone.

## Farming session

A small panel for the run you're on. It opens by itself when you pick a herb (turn that off in the settings), or click **Session** on the herb list, Shift-click the minimap button, or `/herbscout session`.

- The tiles: **herbs** gathered (secondaries included), **nodes** picked, what it's all worth at today's prices, and what that comes to **per hour** of farming (shown after two minutes). Hover one for more.
- The card: the **latest find**, the rarest thing the last node gave, and when. Its edge and the line along the top go grey while you're not gathering.
- Each item you've gathered, with its count and value, most valuable first. Scroll for more.
- The bar along the bottom is your Herbalism until it's maxed, with what you've gained this session in green.

Time counts while you farm: a gap of up to 5 minutes between two nodes counts in full (riding to the next one is farming), a longer one only 30 seconds, so a break doesn't drag down your gold per hour. The clock goes grey while you're not gathering. After 30 minutes without a node, the next one starts a new session. **New session** ends this one at once. **History** lists your last 30 sessions with their time, nodes and value; hover one for its zones, Herbalism gained, gold per hour and items. A session carries on across a `/reload` or logging out.

## Farming routes

Ride your loop once and Herb Scout remembers it, so the route follows the roads and passes you used instead of crossing mountains. Click **Routes** on the herb list, or `/herbscout route`.

1. Click **Record** and ride your loop. The way you've ridden shows in red on the minimap and the world map.
2. Click **Stop**. If you end within 100 yards of where you started (on a path of at least 500), it's closed into a loop.
3. The route shows in blue on both maps. Click a herb in the panel to ring its nodes: gold within 75 yards of the route, grey further away. **Every herb** rings them all.

New nodes GatherMate2 finds near the route join it by themselves, and chat says so; one that's too far away is reported as off the route. Without GatherMate2 you get the line but no nodes.

- The panel gives each herb's nodes on and off the route, its length in yards, and what the nodes on it are worth if all were up.
- A zone can have several routes; one shows at a time. Click a route to show or hide it, right-click it to delete it.
- With the **Routes** addon installed, it draws the line: the route on show is in its list as "Herb Scout path", where you can change its colour and width. Your own routes there aren't touched. Don't optimize that one in Routes, as it would go straight across the mountains again; if you did, hide and show the route in Herb Scout to put it back. To have Herb Scout draw the line instead, turn off "Draw routes with the Routes addon" in the settings.
- Flights, portals and other zones are left out: the path breaks there and picks up where you carry on. Recording carries on across a `/reload`.

## Where to farm

**Zones** lists every zone with the best herb there and what the zone is worth to you:

| Column | What it is |
| --- | --- |
| **Avg node** | What an average node there is worth: the herbs you can pick there, weighted by how many of each you know of. A **?** means no node is known there yet, so every herb on the list counts the same. |
| **Nodes/hr** | How many nodes you've found there per hour of farming. |
| **Per hour** | The two multiplied: what an hour there is worth at today's prices. A zone with cheaper nodes can still beat one with better nodes that are far apart. |

The last two come from your own farming and show once you've spent 10 minutes picking in a zone. Time runs from one node to the next in the same zone, up to 5 minutes for each; the way in from another zone isn't counted. Sessions already in your history count too, when they stayed in one zone with no more than one long gap. Hover a zone to see how long you've farmed there.

The list is sorted by **Per hour**: the zones you've timed, best first, then the others by their average node. Click **Avg node** or **Per hour** to sort by it. Click a zone for its herbs, ranked as in Here; Shift-click it for its map.

## Every herb

**All** lists every herb (or every one your Herbalism can pick: click **Can pick**):

| Column | What it is |
| --- | --- |
| **Skill** | Herbalism needed to pick it; red if yours is too low. |
| **Price** | Auctionator's latest auction house price for one. |
| **Trend** | The price now against its usual price: the median of the earlier days in the last 14, so one odd day doesn't swing it. Green when it's up, red when it's down. Click it for the price graph. |
| **Per node** | What one node is worth: the herbs a node gives on average at that price, plus its secondaries (see below). Icons after a herb's name are its most valuable secondaries. |
| **Have** | How many you have in your bags and bank. |

Click a column header to sort by it. **Scan** (with the auction house open) searches for every herb with Auctionator's Shopping tab, so the prices are fresh.

Hover a herb for the details: the price, the usual price, low and high, how many were up at the last scan, the herbs per node and where that number comes from.

**Price graph.** Click a herb's trend to see what's behind it. **Day** has a bar for each of the 14 days the trend looks at, up to the last day Auctionator saw the herb: the cheapest listing, solid up to the lowest it was that day and pale up to the highest. The white line is the usual price. **Hour** is the last 24 hours, with a bar for each hour you scanned; Auctionator keeps only days, so Herb Scout notes these itself from version 0.6.0 on, for two days. Hover a bar for the price, how many were up, and how it compares with the bar before and the usual price. These are asking prices on the auction house, not what sold.

Click a herb to list its zones beneath it, with each zone's level range: zones you've **picked** it in and zones where GatherMate2 has **nodes on the map** come first, then the rest from a starting list. The zone you're in is green. Click a zone to open its map; Shift-click it for a TomTom waypoint on each of GatherMate2's nodes of that herb there (up to 30). Without TomTom, the game's own map pin goes on one of them.

## Secondaries

Some nodes give more than their herb: Swiftthistle from Mageroyal and Briarthorn, Wildvine from Purple Lotus, and on WoW Forever rarer ones (a Black Lotus, Stranglevine, Rosecap...). Herb Scout learns every item a node gives you and adds each to what that herb's node is worth: how often it comes times its auction house price. Swiftthistle and Wildvine start from a typical rate; anything else counts from the first one you get, but spread over at least 20 nodes, so one lucky drop in your first few nodes doesn't count as one in every node. A herb's tooltip lists its secondaries, how often they come ("15% of nodes", "1 in 40 nodes"), the price of one, and what that adds to an average node. The setting "Count secondaries" leaves them out.

## What your herbs are worth

The **on you** tile is what the herbs and secondaries in your bags and bank are worth at their prices. Hover it for each one. A herb's tooltip gives its own, and the minimap button's tooltip the total. `/herbscout bags` prints it in chat.

## What it learns

As you pick herbs, Herb Scout counts what each node gives you. After 5 nodes of a herb it uses what you actually got instead of a typical 1.6 per node, and the same for Swiftthistle and Wildvine; other secondaries as above. It also notes the zone of each node, which is how zones that aren't on the starting list show up, new ones included, and how fast you find nodes in each zone. `/herbscout forget` clears all of it.

A node is a loot window from an object (not a mob or a chest) with a herb in it, or a loot window right after Herb Gathering.

## Commands

- `/herbscout` shows or hides the window. `/herbscout show` and `/herbscout hide` do one or the other.
- `/herbscout here`, `/herbscout all` and `/herbscout zones` open the window on that view.
- `/herbscout session` shows or hides the farming session panel; `/herbscout session new` starts a new session.
- `/herbscout route` shows or hides the routes panel. `/herbscout route record [herb]` starts recording, `route stop` saves it and `route cancel` throws it away; `route name <name>` renames the one on show.
- `/herbscout bags` prints the herbs in your bags and bank and what they're worth.
- `/herbscout top` prints the five herbs you can pick that are worth the most per node, with the best zone for each.
- `/herbscout find <herb>` opens All with that herb's zones, e.g. `/herbscout find kingsblood`.
- `/herbscout price <herb>` shows or hides that herb's price graph.
- `/herbscout scan` searches the auction house for every herb (it must be open).
- `/herbscout config` opens the settings: size, background, locking the window, only herbs you can pick, counting secondaries in a node, the node tooltips, showing the session panel when you gather, the minimap button, opening with the auction house, and drawing routes with the Routes addon.
- `/herbscout forget` forgets the herbs per node, the zones you've picked in and your pace in each zone.
- `/herbscout debug` prints the version, your Herbalism, which of the other addons it found, how many herbs are priced and how many nodes it has learned from. Handy for bug reports.

Click the minimap button to show the window, Shift-click it for the session panel, right-click it for settings, drag it to move it.

## Licence

MIT, see [LICENSE](LICENSE).
