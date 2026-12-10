package main

import (
	"bufio"
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"strings"
)

// Log checks read CONFORMANCE_LOG_FILE, the standard output of the back under
// test redirected by its launcher (JSON, one event per line). It is the only
// input of the suite outside HTTP; it is read in full after every case and
// never modified. A missing variable or an unreadable file fails the cases.

func (s *suite) readLog() ([]byte, error) {
	if s.cfg.logFile == "" {
		return nil, fmt.Errorf("CONFORMANCE_LOG_FILE is not set: the log of the back under test is required")
	}
	raw, err := os.ReadFile(s.cfg.logFile)
	if err != nil {
		return nil, fmt.Errorf("CONFORMANCE_LOG_FILE %s cannot be read: %v", s.cfg.logFile, err)
	}
	return raw, nil
}

// readSources returns the log and, under exec, the standard error of the back
// (nil without one), each as it is on disk.
func (s *suite) readSources() (logRaw, errRaw []byte, err error) {
	if logRaw, err = s.readLog(); err != nil {
		return nil, nil, err
	}
	if s.cfg.errFile != "" {
		if errRaw, err = os.ReadFile(s.cfg.errFile); err != nil {
			return nil, nil, fmt.Errorf("the standard error of the back %s cannot be read: %v", s.cfg.errFile, err)
		}
	}
	return logRaw, errRaw, nil
}

// readOutputs returns the log and, under exec, the standard error of the
// back: secrets and personal data are searched in both.
func (s *suite) readOutputs() ([]byte, error) {
	logRaw, errRaw, err := s.readSources()
	if err != nil {
		return nil, err
	}
	return joinOutputs(logRaw, errRaw, s.cfg.errFile != ""), nil
}

// joinOutputs is the text the outputs are searched in: the log, then a line
// break and the standard error when the launcher keeps one.
func joinOutputs(logRaw, errRaw []byte, withErr bool) []byte {
	raw := append([]byte(nil), logRaw...)
	if withErr {
		raw = append(append(raw, '\n'), errRaw...)
	}
	return raw
}

// The search of scanLogs is incremental, and finds exactly what a search of
// the whole outputs and of their decoded JSON strings (decodedStrings) would
// find after every case. That whole text is made of lines: the log and the
// standard error are joined by a line break, every decoded string starts
// with one, and turning a text to lower case never moves a line break nor
// makes one. A value without a line break is therefore found in the whole
// text, in clear or without regard to case, only within one of its lines.
// So a value already searched in every line of the outputs as they were at
// the last scan is looked for again only in the lines written since (the
// last line, which may still grow, included) and in their decoded strings; a
// value not searched yet is looked for in every line. When the lines already
// read of an output changed (replaced, truncated, removed and written again),
// that whole output is searched again. A value that is empty or holds a line
// break keeps the search of the whole text.

// logSearch is what scanLogs already searched, for one suite.
type logSearch struct {
	outputs  [2]outputLines  // the log, then the standard error
	searched map[string]bool // "secret:" or "personal:" + value, searched in every line read so far
	lines    bool            // the last scan searched the decoded strings line by line
}

// outputLines is one output as the last scan read it.
type outputLines struct {
	read    bool
	text    []byte
	stable  int    // text[:stable] holds its complete lines
	decoded []byte // decodedLineStrings(text[:stable])
}

// logText is the text of one scan: the lines written since the last scan
// (fresh) and all the lines (full), each part with its decoded strings.
type logText struct {
	search      *logSearch
	raw         []byte // joinOutputs of this scan
	fresh, full [][]byte
	lower       map[*[][]byte][][]byte
}

func (s *suite) newLogText(logRaw, errRaw []byte) *logText {
	if s.logSearch == nil {
		s.logSearch = &logSearch{searched: map[string]bool{}}
	}
	ls := s.logSearch
	t := &logText{search: ls, raw: joinOutputs(logRaw, errRaw, s.cfg.errFile != ""), lower: map[*[][]byte][][]byte{}}
	var doc any
	wholeDocument := json.Unmarshal(t.raw, &doc) == nil // decodedStrings decodes the whole text then
	outputs := [][]byte{logRaw}
	if s.cfg.errFile != "" {
		outputs = append(outputs, errRaw)
	}
	for i, text := range outputs {
		o := &ls.outputs[i]
		stable := bytes.LastIndexByte(text, '\n') + 1
		from := 0
		if o.read && o.stable <= len(text) && bytes.Equal(text[:o.stable], o.text[:o.stable]) {
			from = o.stable // the complete lines read last time are still there, unchanged
		}
		added := decodedLineStrings(text[from:stable])
		decoded := added
		if from > 0 {
			decoded = append(o.decoded, added...)
		}
		last := decodedLineStrings(text[stable:]) // the last line, when not complete yet
		t.fresh = append(t.fresh, text[from:])
		t.full = append(t.full, text)
		if !wholeDocument {
			t.full = append(t.full, decoded, last)
			// The strings of the lines read before are left out only when the
			// scan before searched them line by line. After a scan of the text
			// as one JSON document they were never searched alone, and the
			// document does not hold all of them (a key written twice keeps its
			// last value only): they are all searched then.
			if ls.lines && from > 0 {
				t.fresh = append(t.fresh, added, last)
			} else {
				t.fresh = append(t.fresh, decoded, last)
			}
		}
		*o = outputLines{read: true, text: text, stable: stable, decoded: decoded}
	}
	if wholeDocument {
		strs := appendStrings(nil, doc)
		t.fresh = append(t.fresh, strs)
		t.full = append(t.full, strs)
	}
	ls.lines = !wholeDocument
	return t
}

// has tells whether the text holds v (kind "secret:" or "personal:"; personal
// values without regard to case), then marks v as searched in every line.
func (t *logText) has(kind, v string, foldCase bool) bool {
	key := kind + v
	defer func() { t.search.searched[key] = true }()
	if v == "" || strings.IndexByte(v, '\n') >= 0 {
		whole := append(append([]byte(nil), t.raw...), decodedStrings(t.raw)...)
		if foldCase {
			return bytes.Contains(bytes.ToLower(whole), []byte(strings.ToLower(v)))
		}
		return bytes.Contains(whole, []byte(v))
	}
	parts, want := &t.full, []byte(v)
	if t.search.searched[key] {
		parts = &t.fresh
	}
	searchIn := *parts
	if foldCase {
		want = []byte(strings.ToLower(v))
		if t.lower[parts] == nil {
			for _, p := range *parts {
				t.lower[parts] = append(t.lower[parts], bytes.ToLower(p))
			}
		}
		searchIn = t.lower[parts]
	}
	for _, p := range searchIn {
		if bytes.Contains(p, want) {
			return true
		}
	}
	return false
}

// afterStop reads both outputs once the back stopped: an output that cannot be
// read fails AUT-7 and PRV-1, a secret or personal value found there too. It
// returns true when the outputs are clean.
func (s *suite) afterStop(what string) bool {
	if _, err := s.readOutputs(); err != nil {
		s.record("AUT-7", "log-readable-after-stop", "fail", what+": "+err.Error())
		s.record("PRV-1", "log-readable-after-stop", "fail", what+": "+err.Error())
		return false
	}
	clean := !s.scanLogs(what)
	// The whole log, up to the stop, stays structured (OBS-1).
	if _, err := s.logLines(); err != nil {
		s.record("OBS-1", "structured-logs-after-stop", "fail", what+": "+err.Error())
		clean = false
	}
	return clean
}

// scanLogs looks, after one case, for every secret and every personal value
// injected so far. A finding is reported once, with the case that revealed it.
// It returns true when it reported a new finding. The outputs are read in
// full; a value already searched is looked for only in what is new (see
// logSearch).
func (s *suite) scanLogs(after string) bool {
	if !s.selected("AUT-7") && !s.selected("PRV-1") {
		return false
	}
	logRaw, errRaw, err := s.readSources()
	if err != nil {
		return false // reported once by finishLogChecks
	}
	text := s.newLogText(logRaw, errRaw) // values written with JSON escapes too
	found := false
	s.syncIssued()
	s.mu.Lock()
	secrets := append([]string(nil), s.secrets...)
	personal := append([]string(nil), s.personal...)
	s.mu.Unlock()
	runSecrets, runPersonal := s.cfg.vault.values() // earlier passes of the same run
	secrets, personal = append(secrets, runSecrets...), append(personal, runPersonal...)
	for _, v := range secrets {
		if !s.logFound["secret:"+v] && text.has("secret:", v, false) {
			s.logFound["secret:"+v] = true
			found = true
			if s.selected("AUT-7") {
				s.record("AUT-7", "log-without-token", "fail", "a token, a session or a CSRF value is in the log after "+after)
			}
		}
	}
	for _, v := range personal {
		if !s.logFound["personal:"+v] && text.has("personal:", v, true) {
			s.logFound["personal:"+v] = true
			found = true
			for _, id := range []string{"PRV-1", "AUT-7"} { // AUT-7: a security log without personal data
				if s.selected(id) {
					s.record(id, "log-without-personal-data", "fail", fmt.Sprintf("personal data %q is in the log after %s", v, after))
				}
			}
		}
	}
	return found
}

// finishLogChecks reads the metrics address first (its requests may make the
// back write), searches the logs one last time, then gives the final verdict
// of the log cases and of the metrics (the analytics of the back).
func (s *suite) finishLogChecks() {
	s.finishMetricsCheck()
	s.scanLogs("the readings of the metrics address")
	if s.selected("OBS-1") && s.cfg.logFile != "" { // the lines written during the last requests stay structured
		if _, err := s.logLines(); err != nil {
			s.record("OBS-1", "structured-logs-final", "fail", "after the last requests: "+err.Error())
		} else {
			s.record("OBS-1", "structured-logs-final", "pass", "log read again after the last requests")
		}
	}
	_, err := s.readLog()
	checks := []struct{ id, name string }{
		{"AUT-7", "log-without-token"}, {"AUT-7", "log-without-personal-data"}, {"PRV-1", "log-without-personal-data"},
	}
	s.mu.Lock()
	unreadable := s.issuerUnreadable
	s.mu.Unlock()
	for _, c := range checks {
		if !s.selected(c.id) {
			continue
		}
		if unreadable && c.name == "log-without-token" {
			s.recordOwn(c.id, c.name, "fail", "the values the issuer gave out could not be read: the search for tokens proves nothing")
			continue
		}
		s.mu.Lock()
		injected := len(s.personal)
		s.mu.Unlock()
		switch {
		case err != nil:
			s.record(c.id, c.name, "fail", err.Error())
		case c.name == "log-without-personal-data" && injected == 0:
			s.record(c.id, c.name, "fail", "no personal data was injected: the scan proves nothing")
		case !s.failedCase(c.id, c.name):
			s.record(c.id, c.name, "pass", "log read after every case and after the metrics readings")
		}
	}
}

// finishMetricsCheck: the metrics, the analytics of the back, carry none of
// the tokens, sessions or CSRF values (AUT-7: no token in an analytics tool)
// nor the personal values (PRV-1: nothing personal in the logs nor the
// analytics) known so far, in this pass or an earlier one of the run. Every
// answer of the metrics address read in the pass is searched, to its end:
// with the metrics on, and with them off (an answer there is searched too).
// It returns false when a check failed.
func (s *suite) finishMetricsCheck() bool {
	checks := []struct {
		id, name string
		personal bool
	}{{"AUT-7", "metrics-without-token", false}, {"PRV-1", "metrics-without-personal-data", true}}
	var wanted []int
	for i, c := range checks {
		if s.selected(c.id) {
			wanted = append(wanted, i)
		}
	}
	if len(wanted) == 0 {
		return true
	}
	if s.cfg.metricsURL == "" {
		for _, i := range wanted {
			s.record(checks[i].id, checks[i].name, "skip", "CONFORMANCE_METRICS_URL not set: run with exec to check the metrics")
		}
		return true
	}
	var err error
	if s.cfg.metricsOn {
		_, _, err = s.metricsSum()
	} else {
		_, err = s.probeMetricsOff() // exec and run alike, whatever the selection
	}
	s.syncIssued()
	s.mu.Lock()
	var readings []byte // every metrics answer of the pass, the last one included
	for _, m := range s.metricsSeen {
		readings = append(append(readings, m.body...), '\n')
		readings = append(append(readings, decodedStrings(m.body)...), '\n') // values written with JSON escapes too
		for name, values := range m.header {
			for _, v := range values {
				readings = append(append(readings, name+": "+v...), '\n')
			}
		}
	}
	seen := len(s.metricsSeen)
	unreadable := s.issuerUnreadable
	if err == nil {
		err = s.metricsReadErr // received but not readable whole: never taken for "nothing listens"
	}
	secrets := append([]string(nil), s.secrets...)
	personal := append([]string(nil), s.personal...)
	s.mu.Unlock()
	if !s.cfg.metricsOn && seen == 0 && err == nil {
		return true // metrics off and nothing listens: nothing is served
	}
	runSecrets, runPersonal := s.cfg.vault.values()
	ok := true
	for _, i := range wanted {
		c := checks[i]
		values := append(append([]string(nil), secrets...), runSecrets...)
		if c.personal {
			values = append(append([]string(nil), personal...), runPersonal...)
		}
		switch {
		case err != nil:
			s.record(c.id, c.name, "fail", err.Error())
			ok = false
			continue
		case !c.personal && unreadable:
			s.recordOwn(c.id, c.name, "fail", "the values the issuer gave out could not be read: the search for tokens proves nothing")
			ok = false
			continue
		case len(values) == 0:
			s.record(c.id, c.name, "fail", "nothing was injected: the scan proves nothing")
			ok = false
			continue
		}
		leak := ""
		for _, v := range values {
			if v == "" {
				continue
			}
			if c.personal && bytes.Contains(bytes.ToLower(readings), []byte(strings.ToLower(v))) {
				leak = fmt.Sprintf("personal data %q is in the metrics", v)
			} else if !c.personal && bytes.Contains(readings, []byte(v)) {
				leak = "a token, a session or a CSRF value is in the metrics"
			}
			if leak != "" {
				break
			}
		}
		if leak != "" {
			s.record(c.id, c.name, "fail", leak)
			ok = false
		} else {
			s.record(c.id, c.name, "pass", fmt.Sprintf("%d answers of the metrics address read to their end and searched", seen))
		}
	}
	return ok
}

func (s *suite) failedCase(id, name string) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	for _, r := range s.results {
		if r.ID == id && r.Case == name && r.Status == "fail" {
			return true
		}
	}
	return false
}

// logLines returns the non-empty lines of the log, each decoded as JSON.
func (s *suite) logLines() ([]map[string]any, error) {
	raw, err := s.readLog()
	if err != nil {
		return nil, err
	}
	var out []map[string]any
	sc := bufio.NewScanner(bytes.NewReader(raw))
	sc.Buffer(make([]byte, 0, 64*1024), 4<<20)
	n := 0
	for sc.Scan() {
		n++
		line := bytes.TrimSpace(sc.Bytes())
		if len(line) == 0 {
			continue
		}
		var m map[string]any
		if err := json.Unmarshal(line, &m); err != nil || m == nil { // null decodes without error
			return nil, fmt.Errorf("log line %d is not a JSON object (structured logs required): %.120s", n, line)
		}
		out = append(out, m)
	}
	if err := sc.Err(); err != nil {
		return nil, err
	}
	// The standard error, when the launcher keeps it, may stay empty; any line
	// written there is a log line too and must be structured.
	if s.cfg.errFile != "" {
		errRaw, err := os.ReadFile(s.cfg.errFile)
		if err != nil {
			return nil, fmt.Errorf("the standard error of the back %s cannot be read: %v", s.cfg.errFile, err)
		}
		for i, line := range bytes.Split(errRaw, []byte("\n")) {
			if line = bytes.TrimSpace(line); len(line) == 0 {
				continue
			}
			var m map[string]any
			if err := json.Unmarshal(line, &m); err != nil || m == nil { // null decodes without error
				return nil, fmt.Errorf("line %d of the standard error is not a JSON object (structured logs required): %.120s", i+1, line)
			}
			out = append(out, m)
		}
	}
	return out, nil
}

// logHasValue tells whether some log event carries this exact string value.
func logHasValue(events []map[string]any, want string) bool {
	var walk func(v any) bool
	walk = func(v any) bool {
		switch t := v.(type) {
		case string:
			return t == want
		case map[string]any:
			for _, x := range t {
				if walk(x) {
					return true
				}
			}
		case []any:
			for _, x := range t {
				if walk(x) {
					return true
				}
			}
		}
		return false
	}
	for _, e := range events {
		if walk(e) {
			return true
		}
	}
	return false
}
