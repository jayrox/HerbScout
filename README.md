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

- **Green** herbs are worth going for: a node is worth at least 60% of the best one here. The best one says so.
- **White** ones are worth it if they're on your way.
- **Grey** ones are a skip: a node is worth less than a quarter of the best one here.
- **Nodes** is each herb's share of the nodes known in this zone (GatherMate2's, plus the ones you picked).
- The line under the title gives what an average node here is worth, and the best herb.
- Shift-click a herb for TomTom waypoints to its nodes in this zone.

**Node tooltips.** Hover a herb in the world, or on the minimap, and its tooltip says what the node is worth and how it ranks here, e.g. "best here: 49s a node, #1 of 4 here". Where the minimap shows two nodes at once, each gets its own line, so you can see at a glance which to pick first. It works on GatherMate2's world map pins too, for the zone the map shows. Turn it off in the settings.

The minimap button's tooltip lists the five best herbs to farm now, and the best one in your zone.

## Where to farm

**Zones** lists every zone by what an average node there is worth to you: the herbs you can pick there, weighted by how many of each you know of. Each line shows the best herb there and how many nodes are known. Click a zone for its herbs, ranked as in Here; Shift-click it for its map. A zone where no node is known yet counts every herb on the list the same, and says so.

## Every herb

**All** lists every herb (or every one your Herbalism can pick: click **Can pick**):

| Column | What it is |
| --- | --- |
| **Skill** | Herbalism needed to pick it; red if yours is too low. |
| **Price** | Auctionator's latest auction house price for one. `~` means the auction house hasn't seen it and the price is what it sold for in your Auction Ledger. |
| **Trend** | The price now against its usual price: the median of the earlier days in the last 14, so one odd day doesn't swing it. Green when it's up, red when it's down. |
| **Per node** | What one node is worth: the herbs a node gives on average at that price, plus its secondaries (see below). Icons after a herb's name are its most valuable secondaries. |
| **Sells** | From Auction Ledger: the share of your herbs posted in the last 30 days that sold. A high price that never sells isn't worth much. |
| **Have** | How many you have in your bags and bank. |

Click a column header to sort by it. **Scan** (with the auction house open) searches for every herb with Auctionator's Shopping tab, so the prices are fresh.

Hover a herb for the details: the price, the usual price, low and high, how many were up at the last scan, the herbs per node and where that number comes from, and your auctions of it.

Click a herb to list its zones beneath it, with each zone's level range: zones you've **picked** it in and zones where GatherMate2 has **nodes on the map** come first, then the rest from a starting list. The zone you're in is green. Click a zone to open its map; Shift-click it for a TomTom waypoint on each of GatherMate2's nodes of that herb there (up to 30). Without TomTom, the game's own map pin goes on one of them.

## Secondaries

Some nodes give more than their herb: Swiftthistle from Mageroyal and Briarthorn, Wildvine from Purple Lotus, and on WoW Forever rarer ones (a Black Lotus, Stranglevine, Rosecap...). Herb Scout learns every item a node gives you and adds each to what that herb's node is worth: how often it comes times its auction house price. Swiftthistle and Wildvine start from a typical rate; anything else counts from the first one you get, but spread over at least 20 nodes, so one lucky drop in your first few nodes doesn't count as one in every node. A herb's tooltip lists its secondaries, how often they come ("15% of nodes", "1 in 40 nodes") and what they add. The setting "Count secondaries" leaves them out.

## What your herbs are worth

Under the list, **On you** is what the herbs and secondaries in your bags and bank are worth at their prices. Hover it for each one. A herb's tooltip gives its own, and the minimap button's tooltip the total. `/herbscout bags` prints it in chat.

## What it learns

As you pick herbs, Herb Scout counts what each node gives you. After 5 nodes of a herb it uses what you actually got instead of a typical 1.6 per node, and the same for Swiftthistle and Wildvine; other secondaries as above. It also notes the zone of each node, which is how zones that aren't on the starting list show up. `/herbscout forget` clears all of it.

A node is a loot window from an object (not a mob or a chest) with a herb in it, or a loot window right after Herb Gathering.

## Commands

- `/herbscout` shows or hides the window. `/herbscout show` and `/herbscout hide` do one or the other.
- `/herbscout here`, `/herbscout all` and `/herbscout zones` open the window on that view.
- `/herbscout bags` prints the herbs in your bags and bank and what they're worth.
- `/herbscout top` prints the five herbs you can pick that are worth the most per node, with the best zone for each.
- `/herbscout find <herb>` opens All with that herb's zones, e.g. `/herbscout find kingsblood`.
- `/herbscout scan` searches the auction house for every herb (it must be open).
- `/herbscout config` opens the settings: size, background, locking the window, only herbs you can pick, counting secondaries in a node, the node tooltips, the minimap button, and opening with the auction house.
- `/herbscout forget` forgets the herbs per node and the zones you've picked in.
- `/herbscout debug` prints the version, your Herbalism, which of the other addons it found, how many herbs are priced and how many nodes it has learned from. Handy for bug reports.

Click the minimap button to show the window, right-click it for settings, drag it to move it.

## Licence

MIT, see [LICENSE](LICENSE).
