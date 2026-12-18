package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/rand"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"
	"time"
)

// The tests below pin what scanLogs finds in the outputs of the back, whatever
// the way it reads them: a value is found at the first scan where the
// standard output, the standard error or one of their decoded JSON strings
// holds it (personal values without regard to case), and only then.

// logScanFixture is a suite whose issuer answers, reading a log and, when
// withErr, a standard error, both in a temporary directory.
type logScanFixture struct {
	t        *testing.T
	s        *suite
	out      *bytes.Buffer
	log, err string
}

func newLogScanFixture(t *testing.T, withErr bool) *logScanFixture {
	t.Helper()
	issuer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Write([]byte(`{"issued":[]}`))
	}))
	t.Cleanup(issuer.Close)
	dir := t.TempDir()
	f := &logScanFixture{t: t, out: &bytes.Buffer{}, log: filepath.Join(dir, "back.log")}
	if withErr {
		f.err = filepath.Join(dir, "back.stderr")
	}
	f.s = &suite{cfg: config{issuerURL: issuer.URL, logFile: f.log, errFile: f.err}, out: f.out,
		logFound: map[string]bool{}, client: &http.Client{Timeout: 5 * time.Second}}
	f.write(f.log, "")
	if withErr {
		f.write(f.err, "")
	}
	return f
}

func (f *logScanFixture) write(path, content string) {
	f.t.Helper()
	if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
		f.t.Fatal(err)
	}
}

func (f *logScanFixture) appendTo(path, content string) {
	f.t.Helper()
	fh, err := os.OpenFile(path, os.O_APPEND|os.O_WRONLY|os.O_CREATE, 0o644)
	if err != nil {
		f.t.Fatal(err)
	}
	defer fh.Close()
	if _, err := fh.WriteString(content); err != nil {
		f.t.Fatal(err)
	}
}

func (f *logScanFixture) secret(v ...string) {
	f.s.mu.Lock()
	f.s.secrets = append(f.s.secrets, v...)
	f.s.mu.Unlock()
}

func (f *logScanFixture) personal(v ...string) {
	f.s.mu.Lock()
	f.s.personal = append(f.s.personal, v...)
	f.s.mu.Unlock()
}

// scan runs scanLogs and checks that exactly the keys of want are newly found.
func (f *logScanFixture) scan(step string, want ...string) {
	f.t.Helper()
	before := map[string]bool{}
	for k := range f.s.logFound {
		before[k] = true
	}
	reported := f.s.scanLogs(step)
	var got []string
	for k := range f.s.logFound {
		if !before[k] {
			got = append(got, k)
		}
	}
	sort.Strings(got)
	sort.Strings(want)
	if strings.Join(got, "|") != strings.Join(want, "|") {
		f.t.Fatalf("%s: found %q, want %q", step, got, want)
	}
	if reported != (len(want) > 0) {
		f.t.Fatalf("%s: scanLogs reported %v with %d new findings", step, reported, len(want))
	}
}

func escapeAll(v string) string {
	var b strings.Builder
	for _, r := range v {
		fmt.Fprintf(&b, `\u%04x`, r)
	}
	return b.String()
}

const (
	tokA = "eyJhbGciOiJSUzI1NiJ9.token-A-0123456789.sig-A"
	tokB = "eyJhbGciOiJSUzI1NiJ9.token-B-0123456789.sig-B"
	tokC = "session-C-abcdefghijklmnopqrstuvwxyz"
	tokD = "csrf-D-ABCDEFGHIJKLMNOP"
)

// A secret written before the suite knows it is found once it is learned,
// even if nothing new is written after it.
func TestScanLogsSecretLearnedAfterItWasWritten(t *testing.T) {
	f := newLogScanFixture(t, true)
	f.secret(tokD) // searched from the start, never written
	f.appendTo(f.log, `{"msg":"login","authorization":"Bearer `+tokA+`"}`+"\n")
	f.appendTo(f.err, `{"msg":"warn","session":"`+tokC+`"}`+"\n")
	f.scan("case 1")
	for i := 0; i < 50; i++ {
		f.appendTo(f.log, fmt.Sprintf(`{"msg":"request","n":%d}`+"\n", i))
	}
	f.scan("case 2")
	f.secret(tokA)
	f.scan("case 3", "secret:"+tokA)
	f.scan("case 4") // unchanged outputs: nothing new
	f.secret(tokC)   // in the standard error, written long before
	f.scan("case 5", "secret:"+tokC)
}

// A secret cut between two readings of the outputs (the back was writing it)
// is found once its end is written, in clear or escaped, in either output.
func TestScanLogsSecretCutBetweenTwoReadings(t *testing.T) {
	f := newLogScanFixture(t, true)
	f.secret(tokA, tokB, tokC, tokD)
	f.appendTo(f.log, `{"msg":"start"}`+"\n"+`{"msg":"login","authorization":"Bearer `+tokA[:17])
	f.scan("case 1")
	f.appendTo(f.log, tokA[17:30])
	f.scan("case 2")
	f.appendTo(f.log, tokA[30:]+`"}`+"\n")
	f.scan("case 3", "secret:"+tokA)
	esc := escapeAll(tokB) // only the decoded JSON string holds it
	f.appendTo(f.log, `{"msg":"refresh","token":"`+esc[:40])
	f.scan("case 4")
	f.appendTo(f.log, esc[40:]+`"}`+"\n")
	f.scan("case 5", "secret:"+tokB)
	f.appendTo(f.err, "panic: "+tokC[:5])
	f.scan("case 6")
	f.appendTo(f.err, tokC[5:]+"\n")
	f.scan("case 7", "secret:"+tokC)
	// The two halves on two lines, or at the end of the standard output and
	// the start of the standard error, are not the secret.
	f.appendTo(f.log, tokD[:8]+"\n"+tokD[8:]+"\n"+tokD[:8])
	f.appendTo(f.err, tokD[8:])
	f.scan("case 8")
}

// The outputs are the standard output then the standard error, both growing;
// either may be replaced, truncated or removed between two readings: what it
// holds then is searched again in full.
func TestScanLogsOutputsGrowReplacedTruncatedRemoved(t *testing.T) {
	f := newLogScanFixture(t, true)
	f.secret(tokD)
	old := `{"msg":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}` + "\n"
	f.appendTo(f.log, old+old)
	f.appendTo(f.err, `{"msg":"e1"}`+"\n")
	f.secret(tokA, tokB, tokC)
	f.scan("both grow 1")
	f.appendTo(f.log, `{"msg":"more"}`+"\n")
	f.appendTo(f.err, `{"msg":"e2","t":"`+tokA+`"}`+"\n")
	f.scan("both grow 2", "secret:"+tokA)

	// Replaced in place, same length: a secret where lines were already searched.
	same := `{"msg":"` + tokB + strings.Repeat("b", len(old)-len(tokB)-11) + `"}` + "\n"
	if len(same) != len(old) {
		t.Fatalf("fixture: %d != %d", len(same), len(old))
	}
	f.write(f.log, old+same+`{"msg":"more"}`+"\n")
	f.scan("replaced", "secret:"+tokB)

	// Truncated, then shorter than before with a secret.
	f.write(f.log, "")
	f.scan("truncated")
	f.write(f.log, `{"s":"`+tokC+`"}`+"\n")
	f.scan("rewritten shorter", "secret:"+tokC)

	// Removed: nothing is reported by the scan (finishLogChecks reports it),
	// then written again.
	const tokE = "token-E-written-after-removal"
	f.secret(tokE)
	if err := os.Remove(f.log); err != nil {
		t.Fatal(err)
	}
	f.scan("log removed")
	f.write(f.log, "x\n"+tokE+"\n")
	f.scan("log back", "secret:"+tokE)
	const tokF = "token-F-in-a-new-standard-error"
	f.secret(tokF)
	if err := os.Remove(f.err); err != nil {
		t.Fatal(err)
	}
	f.scan("stderr removed")
	f.write(f.err, tokF)
	f.scan("stderr back", "secret:"+tokF)
}

// Values written with JSON escapes are found, in a log line, in a whole log
// that is a single JSON document over several lines, and once the log grows
// past that document.
func TestScanLogsEscapedForms(t *testing.T) {
	f := newLogScanFixture(t, false)
	f.secret(tokD)
	f.appendTo(f.log, `{"msg":"x","t":"`+escapeAll(tokA)+`"}`+"\n")
	f.scan("case 1")
	f.secret(tokA) // learned after it was written, escaped
	f.scan("case 2", "secret:"+tokA)

	g := newLogScanFixture(t, false)
	g.secret(tokB, tokD)
	// The whole log is one JSON document: only its decoding finds the value.
	g.write(g.log, "{\n  \"event\": \"login\",\n  \"token\": \""+escapeAll(tokB)+"\"\n}\n")
	g.scan("whole document", "secret:"+tokB)
	g.secret(tokC)
	g.appendTo(g.log, `{"msg":"next","s":"`+escapeAll(tokC)+`"}`+"\n")
	g.scan("document then a line", "secret:"+tokC)

	// The last line, not ended yet, is a JSON document by itself: its strings
	// are searched too, for a value learned once it is written.
	for _, withErr := range []bool{false, true} {
		k := newLogScanFixture(t, withErr)
		k.secret(tokD)
		k.appendTo(k.log, `{"msg":"first"}`+"\n"+`{"t":"`+escapeAll(tokC)+`"}`)
		k.scan("last line not ended")
		k.secret(tokC)
		k.scan("value learned, last line still not ended", "secret:"+tokC)
	}

	h := newLogScanFixture(t, false)
	h.secret(tokD)
	h.write(h.log, "{\n  \"token\": \""+escapeAll(tokB)+"\"\n}\n")
	h.scan("whole document, value unknown")
	h.appendTo(h.log, `{"msg":"next"}`+"\n") // no longer one document
	h.secret(tokB)
	h.scan("value learned once the document is gone") // the lines alone never decode it
}

// Personal values are found without regard to case, in clear or escaped,
// learned before or after they were written, cut or not.
func TestScanLogsPersonalDataIgnoresCase(t *testing.T) {
	f := newLogScanFixture(t, true)
	const mail, name, accented = "Alice.Martin@Example.com", "Bob Durand", "Zoë Lefèvre"
	f.personal("never-written@example.com")
	f.appendTo(f.log, `{"msg":"signup","user":"bob durand"}`+"\n")
	f.scan("case 1")
	f.personal(mail, name)
	f.scan("case 2", "personal:"+name)
	f.appendTo(f.log, `{"msg":"x","email":"ALICE.MAR`)
	f.scan("case 3")
	f.appendTo(f.log, `TIN@EXAMPLE.COM"}`+"\n")
	f.scan("case 4", "personal:"+mail)
	f.personal(accented)
	f.appendTo(f.err, `{"m":"`+escapeAll("ZOË LEFÈVRE")+`"}`+"\n")
	f.scan("case 5", "personal:"+accented)
	f.personal("", "line\nbreak") // degenerate values keep their former meaning
	f.appendTo(f.log, "LINE\nBREAK\n")
	f.scan("case 6", "personal:", "personal:line\nbreak")
}

// referenceDecodedStrings is decodedStrings as it was before the search became
// incremental, word for word: the reference never goes through the code under
// test, so a fault in the rewritten decoding shows as a difference.
func referenceDecodedStrings(raw []byte) []byte {
	var out []byte
	var walk func(v any)
	walk = func(v any) {
		switch x := v.(type) {
		case string:
			out = append(append(out, '\n'), x...)
		case []any:
			for _, e := range x {
				walk(e)
			}
		case map[string]any:
			for k, e := range x {
				out = append(append(out, '\n'), k...)
				walk(e)
			}
		}
	}
	var doc any
	if json.Unmarshal(raw, &doc) == nil {
		walk(doc)
		return out
	}
	for _, line := range bytes.Split(raw, []byte("\n")) {
		if json.Unmarshal(line, &doc) == nil {
			walk(doc)
		}
	}
	return out
}

// A log that is one JSON document with a key written twice: the decoded
// document keeps the last value only, so an escaped secret under the first
// one is found neither before nor after the change. Once a line is added the
// log is read line by line, and the line that holds the secret, a JSON
// document by itself, gives it away: lines read while the log was one
// document were never searched alone, they are all searched then.
func TestScanLogsDuplicateKeyThenLines(t *testing.T) {
	const tok = "secret-dupkey-0123456789"
	for _, withErr := range []bool{false, true} {
		f := newLogScanFixture(t, withErr)
		found := map[string]bool{}
		f.secret(tok)
		f.write(f.log, "[{\"a\":\n{\"k\":\""+escapeAll(tok)+"\"}\n,\"a\":1}]\n")
		if want, _ := referenceScan(f.log, f.err, []string{tok}, nil, found); len(want) != 0 {
			t.Fatalf("the full search finds %v in the document, the case no longer hides the value", want)
		}
		f.scan("one document, the key written twice")
		f.appendTo(f.log, `{"msg":"next"}`+"\n")
		if want, _ := referenceScan(f.log, f.err, []string{tok}, nil, found); len(want) != 1 {
			t.Fatalf("the full search finds %v once the log is read line by line, want the secret", want)
		}
		f.scan("a line added: no longer one document", "secret:"+tok)
	}
}

// referenceScan is the search scanLogs made before it became incremental:
// both outputs and their decoded strings, read in full after every case.
func referenceScan(logFile, errFile string, secrets, personal []string, found map[string]bool) ([]string, bool) {
	raw, err := os.ReadFile(logFile)
	if err != nil {
		return nil, false
	}
	if errFile != "" {
		errRaw, err := os.ReadFile(errFile)
		if err != nil {
			return nil, false
		}
		raw = append(append(raw, '\n'), errRaw...)
	}
	raw = append(raw, referenceDecodedStrings(raw)...)
	var got []string
	for _, v := range secrets {
		if !found["secret:"+v] && bytes.Contains(raw, []byte(v)) {
			found["secret:"+v] = true
			got = append(got, "secret:"+v)
		}
	}
	for _, v := range personal {
		if !found["personal:"+v] && bytes.Contains(bytes.ToLower(raw), []byte(strings.ToLower(v))) {
			found["personal:"+v] = true
			got = append(got, "personal:"+v)
		}
	}
	return got, true
}

// Random outputs (lines and partial lines, JSON with escapes, mixed case,
// multi-byte and invalid UTF-8, documents over several lines, replacement,
// truncation, removal) and random values learned along the way: scanLogs
// finds each value at the same scan as the full search.
func TestScanLogsMatchesFullSearch(t *testing.T) {
	rng := rand.New(rand.NewSource(20261210))
	pieces := []string{"a", "b", "A", "B", "ab", "Ab", "é", "É", "K", "k", "K", "\xc3", "\xa9", " ", ":", "\n", "\n", "\n", `"`, `\`}
	word := func(n int) string {
		var b strings.Builder
		for i := 0; i < n; i++ {
			b.WriteString(pieces[rng.Intn(len(pieces)-4)]) // no line break, quote or backslash in a value
		}
		return b.String()
	}
	chunk := func() string {
		switch rng.Intn(7) {
		case 0:
			return `{"k":"` + word(1+rng.Intn(5)) + `"}` + "\n"
		case 3:
			return `{"e":"` + escapeAll(word(1+rng.Intn(4))) + `"}` // a line not ended yet
		case 1:
			return `{"` + word(2) + `":"` + escapeAll(word(1+rng.Intn(4))) + `"}` + "\n"
		case 2:
			return "{\n\"m\": \"" + escapeAll(word(1+rng.Intn(3))) + "\"\n}\n"
		case 4: // arrays and nested objects: every string of them is decoded
			return `["` + escapeAll(word(1+rng.Intn(3))) + `",{"` + word(2) + `":["` + escapeAll(word(1+rng.Intn(3))) + `","` + escapeAll(word(1+rng.Intn(3))) + `"]}]` + "\n"
		default:
			var b strings.Builder
			for i := rng.Intn(12); i > 0; i-- {
				b.WriteString(pieces[rng.Intn(len(pieces))])
			}
			return b.String()
		}
	}
	// A document over three lines whose first value of "a" (an escaped value,
	// known already when there is one) is lost by the decoding of the document
	// and kept by the decoding of its line.
	duplicateKey := func(known []string) string {
		v := word(1 + rng.Intn(3))
		if len(known) > 0 && rng.Intn(4) > 0 {
			v = known[rng.Intn(len(known))]
		}
		return "[{\"a\":\n{\"k\":\"" + escapeAll(v) + "\"}\n,\"a\":1}]\n"
	}
	var findings, personalFindings, wholeDocuments, duplicateKeys, fromOutputs int
	defer func() {
		t.Logf("%d findings, %d of personal values, %d scans of a log that is one JSON document, %d documents with a key written twice, %d values taken from the outputs",
			findings, personalFindings, wholeDocuments, duplicateKeys, fromOutputs)
		if findings < 500 || personalFindings < 100 || wholeDocuments < 50 || duplicateKeys < 100 || fromOutputs < 500 {
			t.Fatal("the random outputs no longer exercise the search")
		}
	}()
	for round := 0; round < 300; round++ {
		withErr := rng.Intn(3) > 0
		f := newLogScanFixture(t, withErr)
		files := []string{f.log}
		if withErr {
			files = append(files, f.err)
		}
		found := map[string]bool{}
		var secrets, personal []string
		for step := 0; step < 25; step++ {
			for i := rng.Intn(4); i > 0; i-- {
				path := files[rng.Intn(len(files))]
				switch op := rng.Intn(22); {
				case op < 14:
					f.appendTo(path, chunk())
				case op < 16:
					f.write(path, chunk()+chunk())
				case op < 18:
					if raw, err := os.ReadFile(path); err == nil && len(raw) > 0 {
						f.write(path, string(raw[:rng.Intn(len(raw))]))
					}
				case op < 20:
					os.Remove(path)
				default:
					f.write(path, duplicateKey(append(append([]string(nil), secrets...), personal...)))
					duplicateKeys++
				}
			}
			// A value taken from what an output holds, any bytes of it: learned
			// after it was written, across lines or in the middle of an escape.
			if raw, err := os.ReadFile(files[rng.Intn(len(files))]); err == nil && len(raw) > 1 && rng.Intn(3) == 0 {
				i := rng.Intn(len(raw) - 1)
				j := i + 1 + rng.Intn(5)
				if j > len(raw) {
					j = len(raw)
				}
				v := string(raw[i:j])
				if rng.Intn(2) == 0 {
					secrets = append(secrets, v)
					f.secret(v)
				} else {
					v = strings.ToUpper(v)
					personal = append(personal, v)
					f.personal(v)
				}
				fromOutputs++
			}
			if rng.Intn(2) == 0 {
				v := word(1 + rng.Intn(3))
				secrets = append(secrets, v)
				f.secret(v)
			}
			if rng.Intn(3) == 0 {
				v := word(1 + rng.Intn(3))
				personal = append(personal, v)
				f.personal(v)
			}
			want, _ := referenceScan(f.log, f.err, secrets, personal, found)
			f.scan(fmt.Sprintf("round %d step %d", round, step), want...)
			findings += len(want)
			for _, k := range want {
				if strings.HasPrefix(k, "personal:") {
					personalFindings++
				}
			}
			if raw, err := os.ReadFile(f.log); err == nil {
				if withErr {
					errRaw, _ := os.ReadFile(f.err)
					raw = append(append(raw, '\n'), errRaw...)
				}
				var doc any
				if json.Unmarshal(raw, &doc) == nil {
					wholeDocuments++
				}
			}
		}
	}
}
