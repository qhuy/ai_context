package logging

import (
	"bytes"
	"context"
	"encoding/json"
	"testing"
)

func TestJSONWithRequestID(t *testing.T) {
	var b bytes.Buffer
	log := New(&b, "warn").With("app", "api").WithGroup("g")
	ctx := WithRequestID(context.Background(), "rid-1")
	log.InfoContext(ctx, "dropped below the level")
	log.WarnContext(ctx, "kept", "k", "v")
	var line map[string]any
	if err := json.Unmarshal(b.Bytes(), &line); err != nil {
		t.Fatalf("not one JSON event: %q", b.String())
	}
	if line["msg"] != "kept" || line["app"] != "api" || RequestID(context.Background()) != "" {
		t.Fatalf("%v", line)
	}
	if g, _ := line["g"].(map[string]any); g["request_id"] != "rid-1" {
		t.Fatalf("request id: %v", line)
	}
}
