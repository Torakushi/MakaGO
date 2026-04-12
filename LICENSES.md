# Licensing

MakaGO ships three kinds of material and they do not share one licence. Here
is which is which.

## Code: GPL-3.0-only, with one additional term

Copyright (C) 2026 Torakushi. Everything under `app/` and `ogs-seed/` that is
source code, plus the build files. Full text in `LICENSE` at the repo root.

You may use, study, modify, redistribute and sell this code under the GNU
General Public License version 3. Those freedoms are not restricted here.

**Additional term under GPLv3 section 7(b).** Section 7(b) of the GPL allows a
licence to require the preservation of specified author attributions. MakaGO
uses it: any covered work you distribute must preserve this attribution in the
Appropriate Legal Notices it displays.

    Based on MakaGO by Torakushi - https://github.com/Torakushi/MakaGO

That is the whole additional term. A fork may be renamed, sold, and changed
beyond recognition. The one thing it may not do is drop the line saying where it
came from. The term is GPL-compatible by construction, since the GPL itself
provides for it, so the code stays free software and F-Droid-eligible.

## Content written and drawn for MakaGO: CC-BY-NC-SA-4.0

Copyright Torakushi. <https://creativecommons.org/licenses/by-nc-sa/4.0/>

- the 12 hand-made tutorial collections (`ogs-seed/local/*.json`, and the same
  puzzles inside `puzzles.db` under `collection_id >= 900000001`, name prefix
  `[MakaGO]`): their positions, their titles and their per-move explanations,
- Maka the tutor (`app/assets/mascot/`) and the app icon
  (`app/assets/icon/`, and the generated Android mipmaps).

Reusing them means: credit Torakushi, link back to this repository, name the
licence, say if you changed anything, keep your version under
CC-BY-NC-SA-4.0, and **do not use them commercially**.

**These assets are NOT under the GPL.** The GPL applies to the code only. The
NonCommercial term is deliberate: the teaching material is not to be sold. One
consequence follows and it is intended, while the GPL lets anyone redistribute
and sell the *code*, the APK as shipped also contains these assets, so
**redistributing the whole app commercially is not permitted**. F-Droid marks
this with a `NonFreeAssets` badge on the listing; that is accepted.

The tutorials live in `ogs-seed/local/*.json`, which is their source.

## Puzzles from OGS: third party, not ours to licence

`puzzles.db` also carries about 26 000 puzzles crawled once from
[OGS](https://online-go.com) (`collection_id < 900000001`), plus the machine
translations of their comments. That material was submitted to OGS by its own
users. **It is not covered by either licence above and MakaGO claims no rights
over it.** It is redistributed as an offline study aid, with the collection
names kept as their authors wrote them.

If you are the author of a collection and want it out, open an issue and it
will be removed from the next release.

## Third party dependencies

The Flutter and Rust dependencies keep their own licences (MIT, BSD, Apache-2.0
and similar), listed in `app/pubspec.lock` and `ogs-seed/Cargo.lock`.
