# Find a host: the shared scroll network (#64)

Portal Roulette's scroll picker has a **Find a host** view. It lists players who rest at an inn or
in a city and are happy for a mage to visit, so a mage can reach them with a Scroll of Liminal
Passage. The list comes from **LibSharedScrollsNetwork-3.0**, a library several addons carry
(LiminalLink among them), so a host listed on any of them shows up.

Portal Roulette is **traveller only**. It never lists the player as a host: it never calls
`SetOpen`, `SetInviteCheck` or `SetAudience`. `Core/ScrollNetwork.lua` is the adapter, and the
picker's view is in `UI/Wheel/Panels.lua` and `UI/Wheel/Roulette.lua`.

## The library

- **LibSharedScrollsNetwork-3.0 r9**, MIT ("the LibSharedScrollsNetwork authors"). Upstream:
  https://github.com/exeDavid/LibSharedScrollsNetwork, tag `r9`. Its README is the API reference.
- Before pinning it, the `r9` tag was checked file by file against the copy LiminalLink 1.6-3 ships,
  the copy reviewed for this feature: identical.
- It's a `.pkgmeta` external at `r9`. The package ships `lib.xml`, `LibSharedScrollsNetwork-3.0.lua`,
  its `LibStub\LibStub.lua` and `LICENSE`. Its `AGENTS.md`, `README.md` and TOC are ignored.
- The TOC loads it after the other libraries, and `.gitignore` keeps it out of the repo.
- `Tools/deploy.ps1` takes the pinned tag's files from a sibling checkout
  (`..\LibSharedScrollsNetwork`, or `$env:LIBSHAREDSCROLLS`) with `git archive`, never from the
  working tree, and checks them in a staging folder before replacing the deployed copy.
- CI fetches it at the pin, lists it in the exact-zip allowlist, and checks that the packaged copy
  is the pinned commit.
- LibStub loads the newest copy any addon carries, and that copy takes over the older one's list
  and callbacks. Since we ship `r9`, the running copy is never older than that
  (`ScrollNetwork.lua`'s `NEEDS_MINOR`).

## What embedding does by itself

Even if the player never opens Find a host, the library, once loaded:
- registers its addon-message prefix and events, and runs a 1 s ticker;
- installs chat filters at login: its channel stays out of the chat window, and the "No player
  named" line about a player it just whispered is hidden for 10 s;
- answers an incoming ask with "closed", since the player isn't listed.

Once it joins its hidden channel (only when Find a host is open, in Portal Roulette's case), it
may take channel ownership: clearing a password and unbanning names it recorded. It hands
ownership over when it leaves. A `Release` from one addon doesn't cut off another that still
holds the channel.

## What the player exposes

Stated in the picker ("Lists hosts anywhere. Browsing joins a shared hidden channel; Ask tells that
host where you are, your level and class.") and in the README:
- **Browsing** (the Find view open) joins the shared hidden channel. Its "who's listed" query is
  public on that channel and names the sender. The view calls `Refresh(false, owner)` when it opens
  and `Release(owner)` when it closes. The library leaves 30 s after the last hold, unless a trip
  is under way.
  - The list fills by itself: hosts reply to the query within 2 s, and every listed host beacons
    every 90 s (dropped after 200 s unheard). The library sends the query at most every 30 s and
    only in its first 90 s on the channel, so the view has no Refresh button.
  - Hosts anywhere are listed (the library drops only the other faction, full groups and
    friends-only hosts we aren't friends with). Those elsewhere come first, in the library's order.
    Hosts in the player's own zone come last, their place shown as "Here", since a scroll to them
    is only a hop across town. The `hideHostsHere` option (off by default) leaves them out, and
    the hint says when that empties the list.
  - While replies to our query may still come (`LOOK_FOR`, 5 s from when it leaves, which is once
    the channel is joined), an empty list reads "Looking for hosts…", not "No one is listed".
- **Ask** whispers the mage's zone, level and class to the one host chosen.
- **Cancel** and **Arrived** tell that host the trip was dropped or completed.

## The trip

1. **Ask** (one at a time; not in combat, preview, a group, a sleeping bag, or without scrolls or
   rest). The answer comes through `Answered`: yes (with the leader who sends the invite) or a
   reason. No answer in 30 s is a no.
2. **The invite** is accepted for the player (`AcceptGroup()` works from addon code:
   `docs/FOREVER-PROBE.md`) only when all of these hold:
   - it comes from the asked host: the same name without realm, a readable inviter GUID, and that
     GUID's server number matching the host's when the host sent one;
   - it's an ordinary invite: no roles, no quest session, and `WillAcceptInviteRemoveQueues()`
     false;
   - the player is solo and out of combat;
   - it arrives within **our own** 60 s window from Ask. The window doesn't depend on the
     library's record, and a direct invite before the host's yes counts.

   Anything else, such as a leader's delegated invite, is left to the player ("Accept <name>'s
   invite yourself").
3. **Joined**: once the inviter's GUID is in the party, the picker switches to its Party view with
   the host chosen. Travel and the summon acceptance (#63) finish the trip.
4. **Arrived** is told once, and only when the arrival is corroborated: a summon from that host,
   then the player standing within 40 yards of them on the same map, within 150 s. An inconclusive
   trip is never reported, since Arrived can prompt the host to remove the mage.
5. **Leave group** is the player's own click, and it re-checks the group first. Nothing leaves the
   group by itself.

## Tests

- `tests/test_scroll_network.lua`: a fake library with r9's API. It covers the view, browsing and
  releasing, hosts and paging, Ask and its answers, every invite guard, joining, arrival, leaving,
  combat and preview.
- `tests/test_scroll_library.lua`: the real r9 from its checkout. It covers an idle login (nobody
  listed, no channel joined), the Find view joining, the release, and a second copy sharing one
  instance with our callbacks intact.
