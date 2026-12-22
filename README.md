# Herb Scout

A WoW Forever addon that tells you which herbs are worth farming right now, which to pick first in the zone you're in, and where to go for the best ones.

## Install

Copy this folder to `World of Warcraft\_forever_\Interface\AddOns\HerbScout\`, or link it there so edits show up after a `/reload`:

```powershell
New-Item -ItemType Junction -Path "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\HerbScout" -Target "C:\dev\HerbScout"
```

Every other addon it reads is optional, but the more you have, the more it can tell you:

- **Auctionator** (strongly recommended): the auction house prices. Without it there are no prices, only where herbs grow.
- **Auction Ledger**: how your own herb auctions went: what share of what you posted sold, and at what price.
- **GatherMate2**: the herb nodes on your map, by zone, and waypoints to them.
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

## Where to farm

**Zones** lists every zone by what an average node there is worth to you: the herbs you can pick there, weighted by how many of each you know of. Each line shows the best herb there and how many nodes are known. Click a zone for its herbs, ranked as in Here; Shift-click it for its map. A zone where no node is known yet counts every herb on the list the same, and says so.

## Every herb

**All** lists every herb (or every one your Herbalism can pick: click **Can pick**):

| Column | What it is |
| --- | --- |
| **Skill** | Herbalism needed to pick it; red if yours is too low. |
| **Price** | Auctionator's latest auction house price for one. `~` means the auction house hasn't seen it and the price is what it sold for in your Auction Ledger. |
| **Trend** | The price now against its usual price: the median of the earlier days in the last 14, so one odd day doesn't swing it. Green when it's up, red when it's down. Click it for the price graph. |
| **Per node** | What one node is worth: the herbs a node gives on average at that price, plus its secondaries (see below). Icons after a herb's name are its most valuable secondaries. |
| **Sells** | From Auction Ledger: the share of your herbs posted in the last 30 days that sold. A high price that never sells isn't worth much. |
| **Have** | How many you have in your bags and bank. |

Click a column header to sort by it. **Scan** (with the auction house open) searches for every herb with Auctionator's Shopping tab, so the prices are fresh.

Hover a herb for the details: the price, the usual price, low and high, how many were up at the last scan, the herbs per node and where that number comes from, and your auctions of it.

**Price graph.** Click a herb's trend to see what's behind it. **Day** has a bar for each of the 14 days the trend looks at, up to the last day Auctionator saw the herb: the cheapest listing, solid up to the lowest it was that day and pale up to the highest. The white line is the usual price. **Hour** is the last 24 hours, with a bar for each hour you scanned; Auctionator keeps only days, so Herb Scout notes these itself from version 0.6.0 on, for two days. Hover a bar for the price, how many were up, and how it compares with the bar before and the usual price. These are asking prices on the auction house, not what sold.

Click a herb to list its zones beneath it, with each zone's level range: zones you've **picked** it in and zones where GatherMate2 has **nodes on the map** come first, then the rest from a starting list. The zone you're in is green. Click a zone to open its map; Shift-click it for a TomTom waypoint on each of GatherMate2's nodes of that herb there (up to 30). Without TomTom, the game's own map pin goes on one of them.

## Secondaries

Some nodes give more than their herb: Swiftthistle from Mageroyal and Briarthorn, Wildvine from Purple Lotus, and on WoW Forever rarer ones (a Black Lotus, Stranglevine, Rosecap...). Herb Scout learns every item a node gives you and adds each to what that herb's node is worth: how often it comes times its auction house price. Swiftthistle and Wildvine start from a typical rate; anything else counts from the first one you get, but spread over at least 20 nodes, so one lucky drop in your first few nodes doesn't count as one in every node. A herb's tooltip lists its secondaries, how often they come ("15% of nodes", "1 in 40 nodes"), the price of one, and what that adds to an average node. The setting "Count secondaries" leaves them out.

## What your herbs are worth

The **on you** tile is what the herbs and secondaries in your bags and bank are worth at their prices. Hover it for each one. A herb's tooltip gives its own, and the minimap button's tooltip the total. `/herbscout bags` prints it in chat.

## What it learns

As you pick herbs, Herb Scout counts what each node gives you. After 5 nodes of a herb it uses what you actually got instead of a typical 1.6 per node, and the same for Swiftthistle and Wildvine; other secondaries as above. It also notes the zone of each node, which is how zones that aren't on the starting list show up, new ones included. `/herbscout forget` clears all of it.

A node is a loot window from an object (not a mob or a chest) with a herb in it, or a loot window right after Herb Gathering.

## Commands

- `/herbscout` shows or hides the window. `/herbscout show` and `/herbscout hide` do one or the other.
- `/herbscout here`, `/herbscout all` and `/herbscout zones` open the window on that view.
- `/herbscout session` shows or hides the farming session panel; `/herbscout session new` starts a new session.
- `/herbscout bags` prints the herbs in your bags and bank and what they're worth.
- `/herbscout top` prints the five herbs you can pick that are worth the most per node, with the best zone for each.
- `/herbscout find <herb>` opens All with that herb's zones, e.g. `/herbscout find kingsblood`.
- `/herbscout price <herb>` shows or hides that herb's price graph.
- `/herbscout scan` searches the auction house for every herb (it must be open).
- `/herbscout config` opens the settings: size, background, locking the window, only herbs you can pick, counting secondaries in a node, the node tooltips, showing the session panel when you gather, the minimap button, and opening with the auction house.
- `/herbscout forget` forgets the herbs per node and the zones you've picked in.
- `/herbscout debug` prints the version, your Herbalism, which of the other addons it found, how many herbs are priced and how many nodes it has learned from. Handy for bug reports.

Click the minimap button to show the window, Shift-click it for the session panel, right-click it for settings, drag it to move it.

## Licence

MIT, see [LICENSE](LICENSE).
