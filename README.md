# RondaLog — the night-watch logbook that cannot be rewritten

**Gnome Tavern Hackathon entry (Gno.land, Onyx testnet).**

In Indonesia, boarding houses (*kos*), warehouses, and neighbourhood
patrols (*ronda*) still keep the night log in a paper book. Pages get
lost. Lines get rewritten after an incident. Nobody can prove who was
on duty, or when.

RondaLog puts that logbook on Gno.land. Every guard post gets one
on-chain log. Guards check in, report incidents, hand the shift over,
and resolve incidents. Every line is signed by its guard and stamped
with the block height. A handover note can never be quietly edited.

## Live deployment

- Realm: `gno.land/r/g1rsrfd75tm69594270rn7pre7wzw6u9sskyf92u/rondalog`
- Web: https://onyx.testnets.gno.land/r/g1rsrfd75tm69594270rn7pre7wzw6u9sskyf92u/rondalog
- Network: Onyx testnet (`onyx-1`)

> Status note: code and tests are complete. The deploy transaction
> needs free test GNOT from the faucet (hCaptcha, human step). See
> `SUBMIT-ARAM.md`. This note is removed once the realm is live.

## What it does

| Function | Who | What |
| --- | --- | --- |
| `CreatePost(name, location, guardName)` | anyone | Open a guard post. Caller is owner + first guard. |
| `JoinPost(postID, guardName)` | anyone | Register as a guard of a post. |
| `CheckIn(postID, note)` | guards | Record "I am on duty". |
| `Report(postID, severity, note)` | guards | Open an incident (severity 1–3). |
| `Resolve(entryID, resolution)` | guards of that post | Close an incident. The report itself is never edited. |
| `Handover(postID, note)` | guards | Leave a note for the next shift. |
| `ClosePost(postID)` | owner | Close a post to new entries. History stays readable. |
| `Stats()`, `PostSummary(id)`, `EntrySummary(id)` | anyone | Read-only queries. |
| `Render(path)` | anyone | Web UI: home, `post/<id>`, `open`, `guide`. |

Rules enforced on-chain:

- Only registered guards can write to a post.
- Only the owner can close a post.
- Incidents resolve once. Check-ins cannot be "resolved".
- Notes are length-capped and markdown-stripped, so one entry cannot
  break the rendered page.
- One key owns at most 20 posts.
- No coins move. The realm holds no funds and has no admin key.

## Try it

Get free test GNOT from https://faucet.gno.land (pick Onyx), then:

```bash
gnokey maketx call \
  -pkgpath "gno.land/r/g1rsrfd75tm69594270rn7pre7wzw6u9sskyf92u/rondalog" \
  -func "CreatePost" -args "Kos Melati" -args "Bekasi, Gate 2" -args "Dimas" \
  -gas-fee 10000ugnot -gas-wanted 10000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 \
  <your-key>
```

Full command list: open the realm page and read the `guide` page.

## Run the tests

Needs the Gno toolchain v1.8.0 and its standard-library sources
(`GNOROOT` must point at the gnolang/gno source tree):

```bash
cd rondalog
gno fmt -diff .
gno lint .
gno test -v .
```

7 tests, all passing: full night shift, stranger rejection,
validation, resolve rules, closed posts, markdown injection,
render pages.

## Layout

- `rondalog/` — the realm (`rondalog.gno`, `render.gno`, tests, `gnomod.toml`)
- `demo/` — demo video + script
- `deploy.sh`, `seed.sh` — deploy to Onyx, then seed a demo post
- `SUBMIT-ARAM.md` — final submission steps for the builder

## Built with AI assistance

This entry was built with AI assistance (Muse, an AI agent) under the
direction of Ahmad Ramdani, a night-shift guard in Bekasi, Indonesia.
The idea comes from his own work: the paper logbook at his post.
Code was reviewed and tested before submission.
