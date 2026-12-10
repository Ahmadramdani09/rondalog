package rondalog

import (
	"strings"
	"testing"
)

var (
	owner    = address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	guard2   = address("g17m4ga9t9dxn8uf06p3cahdavzfexe33ecg8v2s")
	stranger = address("g1dvqd8qgvavqayxklzfdmccd2eps263p43pu2c6")
)

func resetState() {
	posts = nil
	guards = nil
	entries = nil
}

func asUser(cur realm, who address) {
	testing.SetRealm(testing.NewUserRealm(who))
}

func mustPanic(t *testing.T, what string, fn func()) {
	t.Helper()
	if revive(fn) == nil {
		t.Fatalf("expected panic: %s", what)
	}
}

func TestFullNightShift(cur realm, t *testing.T) {
	resetState()
	testing.SetHeight(100)

	asUser(cur, owner)
	postID := CreatePost(cross(cur), "Kos Melati", "Bekasi, Gate 2", "Dimas")
	if postID != 1 {
		t.Fatalf("postID = %d, want 1", postID)
	}

	asUser(cur, guard2)
	JoinPost(cross(cur), postID, "Reno")

	asUser(cur, owner)
	checkInID := CheckIn(cross(cur), postID, "On duty, gate locked")
	incidentID := Report(cross(cur), postID, 3, "Knocking from locked room 7")
	if checkInID != 1 || incidentID != 2 {
		t.Fatalf("entry ids = %d, %d; want 1, 2", checkInID, incidentID)
	}

	if p, e, open := Stats(); p != 1 || e != 2 || open != 1 {
		t.Fatalf("Stats = %d, %d, %d; want 1, 2, 1", p, e, open)
	}
	if !strings.Contains(Render("open"), "room 7") {
		t.Fatal("open page must list the incident")
	}

	// The second guard resolves it; the original report stays untouched.
	asUser(cur, guard2)
	Resolve(cross(cur), incidentID, "Checked with owner, all clear")
	Handover(cross(cur), postID, "Keys in drawer, room 7 quiet")

	if _, _, open := Stats(); open != 0 {
		t.Fatalf("open incidents = %d, want 0", open)
	}
	page := Render("post/1")
	for _, want := range []string{"Kos Melati", "Dimas", "Reno", "RESOLVED", "HANDOVER"} {
		if !strings.Contains(page, want) {
			t.Fatalf("post page missing %q", want)
		}
	}
	if !strings.Contains(Render("open"), "All quiet") {
		t.Fatal("open page must be quiet after resolve")
	}
}

func TestStrangerCannotWrite(cur realm, t *testing.T) {
	resetState()
	asUser(cur, owner)
	postID := CreatePost(cross(cur), "Gudang Timur", "Cikarang", "Dimas")

	asUser(cur, stranger)
	mustPanic(t, "stranger check-in", func() { CheckIn(cross(cur), postID, "I am here") })
	mustPanic(t, "stranger report", func() { Report(cross(cur), postID, 1, "Fake alarm") })
	mustPanic(t, "stranger handover", func() { Handover(cross(cur), postID, "Fake note") })
	mustPanic(t, "stranger close", func() { ClosePost(cross(cur), postID) })
	if _, e, _ := Stats(); e != 0 {
		t.Fatalf("entries = %d, want 0", e)
	}
}

func TestValidation(cur realm, t *testing.T) {
	resetState()
	asUser(cur, owner)
	mustPanic(t, "short post name", func() { CreatePost(cross(cur), "Ko", "Bekasi", "Dimas") })
	postID := CreatePost(cross(cur), "Kos Melati", "Bekasi", "Dimas")
	mustPanic(t, "bad severity", func() { Report(cross(cur), postID, 9, "Something happened") })
	mustPanic(t, "short note", func() { CheckIn(cross(cur), postID, "hi") })
	mustPanic(t, "double join", func() { JoinPost(cross(cur), postID, "Dimas again") })
	mustPanic(t, "missing post", func() { CheckIn(cross(cur), 99, "On duty now") })
}

func TestResolveRules(cur realm, t *testing.T) {
	resetState()
	asUser(cur, owner)
	postID := CreatePost(cross(cur), "Kos Melati", "Bekasi", "Dimas")
	checkInID := CheckIn(cross(cur), postID, "On duty")
	incidentID := Report(cross(cur), postID, 2, "Broken lamp at gate")

	mustPanic(t, "resolve check-in", func() { Resolve(cross(cur), checkInID, "Done") })
	Resolve(cross(cur), incidentID, "Lamp replaced")
	mustPanic(t, "resolve twice", func() { Resolve(cross(cur), incidentID, "Again") })
	mustPanic(t, "resolve missing", func() { Resolve(cross(cur), 99, "Nope") })
}

func TestClosedPostRejectsEntries(cur realm, t *testing.T) {
	resetState()
	asUser(cur, owner)
	postID := CreatePost(cross(cur), "Kos Melati", "Bekasi", "Dimas")
	ClosePost(cross(cur), postID)
	mustPanic(t, "check-in on closed post", func() { CheckIn(cross(cur), postID, "On duty") })

	asUser(cur, guard2)
	mustPanic(t, "join closed post", func() { JoinPost(cross(cur), postID, "Reno") })
	if !strings.Contains(PostSummary(postID), "closed") {
		t.Fatal("summary must say closed")
	}
}

func TestMarkdownInjectionIsCleaned(cur realm, t *testing.T) {
	resetState()
	asUser(cur, owner)
	postID := CreatePost(cross(cur), "# Kos [Melati]", "Bekasi | Gate", "Dimas")
	entryID := CheckIn(cross(cur), postID, "On duty\n# Fake heading [link](x)")
	page := Render("post/1")
	if strings.Contains(page, "# Fake") || strings.Contains(page, "[link]") {
		t.Fatal("user markdown must be stripped")
	}
	if EntrySummary(entryID) == "" {
		t.Fatal("entry summary must exist")
	}
}

func TestRenderPages(cur realm, t *testing.T) {
	resetState()
	if !strings.Contains(Render(""), "No guard post yet") {
		t.Fatal("empty home page")
	}
	if !strings.Contains(Render("guide"), "CreatePost") {
		t.Fatal("guide page must show commands")
	}
	if !strings.Contains(Render("post/7"), "does not exist") {
		t.Fatal("missing post page")
	}
	if !strings.Contains(Render("nope"), "Unknown page") {
		t.Fatal("unknown page")
	}
}
