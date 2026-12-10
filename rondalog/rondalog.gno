// Package rondalog is RondaLog: a tamper-evident night-watch logbook.
//
// A guard post (a boarding house, a warehouse, a neighbourhood patrol)
// gets one on-chain logbook. Guards check in, report incidents, hand the
// shift over, and resolve incidents. Every entry is signed by the guard
// who wrote it and stamped with the block height, so a handover note can
// never be quietly rewritten after the fact.
//
// No coins move in this realm. It holds no funds and has no admin key.
package rondalog

import (
	"chain/runtime"
	"strconv"
	"strings"
)

// RealmPath is the on-chain path of this realm (set at deploy time).
const RealmPath = "gno.land/r/g1rsrfd75tm69594270rn7pre7wzw6u9sskyf92u/rondalog"

// Entry kinds.
const (
	KindCheckIn  = 1
	KindIncident = 2
	KindHandover = 3
)

// Input limits. Notes stay short on purpose: a logbook line, not an essay.
const (
	maxNameLen     = 60
	maxLocationLen = 80
	maxGuardLen    = 40
	maxNoteLen     = 280
	maxPostsPerKey = 20
)

type Post struct {
	ID        int
	Name      string
	Location  string
	Owner     address
	CreatedAt int64 // block height
	Closed    bool
}

type Guard struct {
	PostID int
	Addr   address
	Name   string
}

type Entry struct {
	ID         int
	PostID     int
	Kind       int
	Author     address
	AuthorName string
	Note       string
	Severity   int // incidents only: 1 low, 2 medium, 3 high
	Height     int64
	Resolved   bool
	ResolvedBy address
	Resolution string
}

var (
	posts   []Post
	guards  []Guard
	entries []Entry
)

// caller returns the address that crossed into this realm.
func caller(cur realm) address {
	if !cur.IsCurrent() {
		panic("rondalog: stale realm token")
	}
	return cur.Previous().Address()
}

// clean strips markdown and control characters from user text and
// collapses whitespace, so one entry can never break the rendered page.
func clean(s string) string {
	var b strings.Builder
	for _, r := range s {
		switch r {
		case '\n', '\r', '\t', '|', '`', '#', '<', '>', '[', ']', '(', ')', '*', '_', '\\':
			b.WriteRune(' ')
		default:
			b.WriteRune(r)
		}
	}
	return strings.Join(strings.Fields(b.String()), " ")
}

func requireText(field, s string, min, max int) string {
	s = clean(s)
	if len(s) < min {
		panic("rondalog: " + field + " is too short")
	}
	if len(s) > max {
		panic("rondalog: " + field + " is too long (max " + strconv.Itoa(max) + " chars)")
	}
	return s
}

func findPost(id int) *Post {
	for i := range posts {
		if posts[i].ID == id {
			return &posts[i]
		}
	}
	return nil
}

func findEntry(id int) *Entry {
	for i := range entries {
		if entries[i].ID == id {
			return &entries[i]
		}
	}
	return nil
}

func guardName(postID int, addr address) (string, bool) {
	for _, g := range guards {
		if g.PostID == postID && g.Addr == addr {
			return g.Name, true
		}
	}
	return "", false
}

// requireGuard checks the caller guards this post and returns their name.
func requireGuard(postID int, addr address) string {
	name, ok := guardName(postID, addr)
	if !ok {
		panic("rondalog: caller is not a guard of this post; call JoinPost first")
	}
	return name
}

func requireOpenPost(id int) *Post {
	p := findPost(id)
	if p == nil {
		panic("rondalog: post not found")
	}
	if p.Closed {
		panic("rondalog: post is closed")
	}
	return p
}

func addEntry(postID, kind int, author address, authorName, note string, severity int) int {
	id := len(entries) + 1
	entries = append(entries, Entry{
		ID:         id,
		PostID:     postID,
		Kind:       kind,
		Author:     author,
		AuthorName: authorName,
		Note:       note,
		Severity:   severity,
		Height:     runtime.ChainHeight(),
	})
	return id
}

// CreatePost opens a new guard post. The caller becomes its owner and
// its first guard. Returns the new post ID.
func CreatePost(cur realm, name, location, guardDisplayName string) int {
	who := caller(cur)
	name = requireText("post name", name, 3, maxNameLen)
	location = requireText("location", location, 3, maxLocationLen)
	guardDisplayName = requireText("guard name", guardDisplayName, 2, maxGuardLen)

	owned := 0
	for _, p := range posts {
		if p.Owner == who {
			owned++
		}
	}
	if owned >= maxPostsPerKey {
		panic("rondalog: one key may own at most " + strconv.Itoa(maxPostsPerKey) + " posts")
	}

	id := len(posts) + 1
	posts = append(posts, Post{
		ID:        id,
		Name:      name,
		Location:  location,
		Owner:     who,
		CreatedAt: runtime.ChainHeight(),
	})
	guards = append(guards, Guard{PostID: id, Addr: who, Name: guardDisplayName})
	return id
}

// JoinPost registers the caller as a guard of an open post.
func JoinPost(cur realm, postID int, guardDisplayName string) {
	who := caller(cur)
	requireOpenPost(postID)
	guardDisplayName = requireText("guard name", guardDisplayName, 2, maxGuardLen)
	if _, ok := guardName(postID, who); ok {
		panic("rondalog: caller already guards this post")
	}
	guards = append(guards, Guard{PostID: postID, Addr: who, Name: guardDisplayName})
}

// CheckIn records that a guard is on duty at a post. Returns the entry ID.
func CheckIn(cur realm, postID int, note string) int {
	who := caller(cur)
	requireOpenPost(postID)
	name := requireGuard(postID, who)
	note = requireText("check-in note", note, 3, maxNoteLen)
	return addEntry(postID, KindCheckIn, who, name, note, 0)
}

// Report records an incident. Severity is 1 (low), 2 (medium) or 3 (high).
// Returns the entry ID. The incident stays open until Resolve is called.
func Report(cur realm, postID int, severity int, note string) int {
	who := caller(cur)
	requireOpenPost(postID)
	name := requireGuard(postID, who)
	if severity < 1 || severity > 3 {
		panic("rondalog: severity must be 1, 2 or 3")
	}
	note = requireText("incident note", note, 3, maxNoteLen)
	return addEntry(postID, KindIncident, who, name, note, severity)
}

// Handover records a shift-handover note for the next guard.
func Handover(cur realm, postID int, note string) int {
	who := caller(cur)
	requireOpenPost(postID)
	name := requireGuard(postID, who)
	note = requireText("handover note", note, 3, maxNoteLen)
	return addEntry(postID, KindHandover, who, name, note, 0)
}

// Resolve closes an open incident. Any guard of that post may resolve it;
// the resolution is appended, the original report is never edited.
func Resolve(cur realm, entryID int, resolution string) {
	who := caller(cur)
	e := findEntry(entryID)
	if e == nil {
		panic("rondalog: entry not found")
	}
	if e.Kind != KindIncident {
		panic("rondalog: only incidents can be resolved")
	}
	if e.Resolved {
		panic("rondalog: incident already resolved")
	}
	requireGuard(e.PostID, who)
	e.Resolved = true
	e.ResolvedBy = who
	e.Resolution = requireText("resolution", resolution, 3, maxNoteLen)
}

// ClosePost closes a post to new entries. Owner only. History stays readable.
func ClosePost(cur realm, postID int) {
	who := caller(cur)
	p := findPost(postID)
	if p == nil {
		panic("rondalog: post not found")
	}
	if p.Owner != who {
		panic("rondalog: only the post owner can close it")
	}
	p.Closed = true
}

// Stats returns (posts, entries, open incidents).
func Stats() (int, int, int) {
	open := 0
	for _, e := range entries {
		if e.Kind == KindIncident && !e.Resolved {
			open++
		}
	}
	return len(posts), len(entries), open
}

// PostSummary returns a one-line summary of a post, or "" if it does not exist.
func PostSummary(postID int) string {
	p := findPost(postID)
	if p == nil {
		return ""
	}
	guardCount := 0
	for _, g := range guards {
		if g.PostID == postID {
			guardCount++
		}
	}
	status := "open"
	if p.Closed {
		status = "closed"
	}
	return "Post " + strconv.Itoa(p.ID) + ": " + p.Name + " (" + p.Location + "), " +
		strconv.Itoa(guardCount) + " guard(s), " + status
}

// EntrySummary returns a one-line summary of an entry, or "" if missing.
func EntrySummary(entryID int) string {
	e := findEntry(entryID)
	if e == nil {
		return ""
	}
	return entryLine(*e)
}

func kindLabel(kind int) string {
	switch kind {
	case KindCheckIn:
		return "CHECK-IN"
	case KindIncident:
		return "INCIDENT"
	case KindHandover:
		return "HANDOVER"
	}
	return "ENTRY"
}

func severityLabel(severity int) string {
	switch severity {
	case 1:
		return "low"
	case 2:
		return "medium"
	case 3:
		return "HIGH"
	}
	return "-"
}

func entryLine(e Entry) string {
	line := "#" + strconv.Itoa(e.ID) + " [" + kindLabel(e.Kind)
	if e.Kind == KindIncident {
		line += " " + severityLabel(e.Severity)
	}
	line += "] " + e.AuthorName + " @height " + strconv.FormatInt(e.Height, 10) + ": " + e.Note
	if e.Kind == KindIncident {
		if e.Resolved {
			line += " -> RESOLVED: " + e.Resolution
		} else {
			line += " -> OPEN"
		}
	}
	return line
}
