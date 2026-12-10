package rondalog

import (
	"strconv"
	"strings"
)

// Render serves the realm web UI. gnoweb renders the returned Markdown.
// Paths: "" (home), "post/<id>", "open" (open incidents), "guide".
func Render(path string) string {
	path = strings.Trim(path, "/")
	switch {
	case path == "":
		return renderHome()
	case path == "open":
		return renderOpen()
	case path == "guide":
		return renderGuide()
	case strings.HasPrefix(path, "post/"):
		id, err := strconv.Atoi(strings.TrimPrefix(path, "post/"))
		if err != nil {
			return "# RondaLog\n\nBad post id. Open the home page and pick a post.\n"
		}
		return renderPost(id)
	}
	return "# RondaLog\n\nUnknown page. Try the home page, `open`, or `guide`.\n"
}

func renderHome() string {
	postCount, entryCount, openCount := Stats()
	var b strings.Builder
	b.WriteString("# RondaLog - the night-watch logbook that cannot be rewritten\n\n")
	b.WriteString("Every guard post gets one on-chain logbook. Guards check in, ")
	b.WriteString("report incidents, and hand the shift over. Each line is signed ")
	b.WriteString("by its guard and stamped with the block height.\n\n")
	b.WriteString("Posts: **" + strconv.Itoa(postCount) + "** - Entries: **" +
		strconv.Itoa(entryCount) + "** - Open incidents: **" + strconv.Itoa(openCount) + "**\n\n")

	if postCount == 0 {
		b.WriteString("No guard post yet. Open the first one with `CreatePost` ")
		b.WriteString("(see the `guide` page).\n")
		return b.String()
	}

	b.WriteString("## Guard posts\n\n")
	shown := 0
	for i := len(posts) - 1; i >= 0 && shown < 20; i-- {
		b.WriteString("- " + PostSummary(posts[i].ID) + " - open page `post/" +
			strconv.Itoa(posts[i].ID) + "`\n")
		shown++
	}
	b.WriteString("\nSee all open incidents on the `open` page. ")
	b.WriteString("Commands are on the `guide` page.\n")
	return b.String()
}

func renderPost(id int) string {
	p := findPost(id)
	if p == nil {
		return "# RondaLog\n\nPost " + strconv.Itoa(id) + " does not exist.\n"
	}
	var b strings.Builder
	b.WriteString("# " + p.Name + "\n\n")
	b.WriteString("Location: " + p.Location + "\n\n")
	b.WriteString("Owner: `" + p.Owner.String() + "` - Created at height " +
		strconv.FormatInt(p.CreatedAt, 10))
	if p.Closed {
		b.WriteString(" - **CLOSED**")
	}
	b.WriteString("\n\n## Guards\n\n")
	for _, g := range guards {
		if g.PostID == id {
			b.WriteString("- " + g.Name + " (`" + g.Addr.String() + "`)\n")
		}
	}
	b.WriteString("\n## Log (newest first)\n\n")
	shown := 0
	for i := len(entries) - 1; i >= 0 && shown < 30; i-- {
		if entries[i].PostID == id {
			b.WriteString("- " + entryLine(entries[i]) + "\n")
			shown++
		}
	}
	if shown == 0 {
		b.WriteString("No entries yet. The first guard on duty calls `CheckIn`.\n")
	}
	return b.String()
}

func renderOpen() string {
	var b strings.Builder
	b.WriteString("# Open incidents\n\n")
	shown := 0
	for i := len(entries) - 1; i >= 0 && shown < 30; i-- {
		e := entries[i]
		if e.Kind == KindIncident && !e.Resolved {
			b.WriteString("- Post " + strconv.Itoa(e.PostID) + " " + entryLine(e) + "\n")
			shown++
		}
	}
	if shown == 0 {
		b.WriteString("All quiet. No open incidents.\n")
	}
	return b.String()
}

func renderGuide() string {
	return "# How to use RondaLog\n\n" +
		"Realm: `" + RealmPath + "` on the Onyx testnet (`onyx-1`).\n\n" +
		"Get free test GNOT from the faucet, then call the realm with `gnokey`. " +
		"Replace `<your-key>` with your key name.\n\n" +
		"## 1. Open a guard post\n\n" +
		"```\n" +
		"gnokey maketx call -pkgpath \"" + RealmPath + "\" -func \"CreatePost\" " +
		"-args \"Kos Melati\" -args \"Bekasi, Gate 2\" -args \"Dimas\" " +
		"-gas-fee 10000ugnot -gas-wanted 10000000 -chainid onyx-1 " +
		"-remote https://rpc.onyx.testnets.gno.land:443 <your-key>\n" +
		"```\n\n" +
		"## 2. Join as a guard, then check in\n\n" +
		"```\n" +
		"gnokey maketx call -pkgpath \"" + RealmPath + "\" -func \"JoinPost\" " +
		"-args \"1\" -args \"Reno\" -gas-fee 10000ugnot -gas-wanted 10000000 " +
		"-chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 <your-key>\n" +
		"gnokey maketx call -pkgpath \"" + RealmPath + "\" -func \"CheckIn\" " +
		"-args \"1\" -args \"On duty, gate locked\" -gas-fee 10000ugnot -gas-wanted 10000000 " +
		"-chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 <your-key>\n" +
		"```\n\n" +
		"## 3. Report and resolve an incident\n\n" +
		"Severity: 1 low, 2 medium, 3 high.\n\n" +
		"```\n" +
		"gnokey maketx call -pkgpath \"" + RealmPath + "\" -func \"Report\" " +
		"-args \"1\" -args \"2\" -args \"Knocking from locked room 7\" " +
		"-gas-fee 10000ugnot -gas-wanted 10000000 -chainid onyx-1 " +
		"-remote https://rpc.onyx.testnets.gno.land:443 <your-key>\n" +
		"gnokey maketx call -pkgpath \"" + RealmPath + "\" -func \"Resolve\" " +
		"-args \"2\" -args \"Checked with owner, all clear\" " +
		"-gas-fee 10000ugnot -gas-wanted 10000000 -chainid onyx-1 " +
		"-remote https://rpc.onyx.testnets.gno.land:443 <your-key>\n" +
		"```\n\n" +
		"## 4. Hand the shift over\n\n" +
		"```\n" +
		"gnokey maketx call -pkgpath \"" + RealmPath + "\" -func \"Handover\" " +
		"-args \"1\" -args \"Keys in drawer, room 7 quiet since 03.10\" " +
		"-gas-fee 10000ugnot -gas-wanted 10000000 -chainid onyx-1 " +
		"-remote https://rpc.onyx.testnets.gno.land:443 <your-key>\n" +
		"```\n\n" +
		"Read the log on the home page, `post/<id>`, and `open` pages.\n"
}
