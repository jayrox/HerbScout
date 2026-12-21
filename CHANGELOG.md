# Changelog

Versions follow [Semantic Versioning](https://semver.org): MAJOR.MINOR.PATCH.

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
