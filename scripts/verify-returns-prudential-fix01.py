#!/usr/bin/env python3
"""Fix 1 of 12 (RET-09, RET-10, PRU-09, PRU-26) persona checks.

Runs against an ISOLATED DRAFT backend only, as real signed-in synthetic personas through the
Data API (read-only calls and refusal checks). Fixtures: .lovable/reviews/returns-prudential/
fix-01-fixtures.sql. Passwords are read from files in $F1_QA_DIR (never stored in the repo).

  python3 scripts/verify-returns-prudential-fix01.py observe out.json   # record what each persona gets
  python3 scripts/verify-returns-prudential-fix01.py assert  out.json   # check the post-fix expectations
"""
import json, os, sys, urllib.request, urllib.error

BASE = os.environ.get("F1_API", "http://127.0.0.1:8001")
ANON = os.environ["SUPABASE_ANON_KEY"]
QA = os.environ.get("F1_QA_DIR", "/tmp/f1/qa")
assert BASE.startswith("http://127.0.0.1"), "draft backend only"
A, B = "f1000000-0000-4000-8000-00000000000a", "f1000000-0000-4000-8000-00000000000b"
FA_SEALED, FA_DRAFT = "f1000000-0000-4000-8000-0000000000a4", "f1000000-0000-4000-8000-0000000000a5"
FB_SEALED = "f1000000-0000-4000-8000-0000000000b4"
VA_SEALED, VA_DRAFT, VB_SEALED, VB_DRAFT = [f"f1000000-0000-4000-8000-0000000000{x}" for x in ("a6", "a7", "b6", "b7")]
ASSESSMENT = "f1000000-0000-4000-8000-0000000000c1"

def call(method, path, token=None, body=None, prefer=None):
    h = {"apikey": ANON, "Content-Type": "application/json", "Authorization": f"Bearer {token or ANON}"}
    if prefer: h["Prefer"] = prefer
    req = urllib.request.Request(BASE + path, method=method, headers=h, data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try: return e.code, json.loads(t)
        except Exception: return e.code, t

def login(name):
    pw = open(f"{QA}/pw-{name}").read().strip()
    s, d = call("POST", "/auth/v1/token?grant_type=password", body={"email": f"qa-f1-{name}@qa.olras.invalid", "password": pw})
    assert s == 200, (name, s, d); return d["access_token"]

def rpc(tok, fn, args):
    s, d = call("POST", f"/rest/v1/rpc/{fn}", tok, args)
    if s >= 400: return {"refused": (d or {}).get("code") if isinstance(d, dict) else s, "message": (d or {}).get("message") if isinstance(d, dict) else str(d)}
    return d

def entities(rows, key="entity_id"):
    return sorted({r[key] for r in rows}) if isinstance(rows, list) else rows

def refs(rows):
    return sorted(r.get("filing_reference") or "" for r in rows) if isinstance(rows, list) else rows

def table(tok, t):
    s, d = call("GET", f"/rest/v1/{t}?select=entity_id&entity_id=in.({A},{B})", tok)
    return entities(d) if s == 200 else {"refused": s}

def observe():
    out = {}
    for who in ("entity-a", "officer", "viewonly"):
        tok = login(who); o = out[who] = {}
        o["queue_v2"] = refs(rpc(tok, "returns_filing_queue_v2", {}))
        o["queue_v2_entities"] = entities(rpc(tok, "returns_filing_queue_v2", {}))
        o["queue_counts"] = rpc(tok, "returns_filing_queue_counts", {})
        o["queue_legacy"] = refs(rpc(tok, "returns_filing_queue", {}))
        for lab, ent in (("A", A), ("B", B)):
            cal = rpc(tok, "returns_entity_calendar", {"_entity_id": ent})
            o[f"calendar_{lab}"] = refs(cal)
            ser = rpc(tok, "returns_metric_series", {"_entity_id": ent})
            o[f"metric_series_{lab}"] = len(ser) if isinstance(ser, list) else ser
            opt = rpc(tok, "returns_new_return_options", {"_entity_id": ent})
            o[f"new_return_options_{lab}"] = len(opt) if isinstance(opt, list) else opt
        for lab, f in (("A", FA_SEALED), ("B", FB_SEALED)):
            for fn in ("returns_filing_detail", "returns_filing_workflow_state", "returns_filing_related_cases", "returns_filing_metrics_display"):
                r = rpc(tok, fn, {"_filing_id": f})
                o[f"{fn}_{lab}"] = r if isinstance(r, dict) and "refused" in r else "ok"
        for t in ("return_filing_evidence", "return_filing_extensions", "return_overdue_events"):
            o[t] = table(tok, t)
        o["validate_sealed_A"] = rpc(tok, "returns_validate_filing", {"_version_id": VA_SEALED})
        o["validate_sealed_B_no_rows"] = rpc(tok, "returns_validate_filing", {"_version_id": VB_SEALED})
        if who != "officer":  # refusal check only; the officer's recalculation is a positive action
            o["validate_unsealed_B"] = rpc(tok, "returns_validate_filing", {"_version_id": VB_DRAFT})
        o["extract_metrics"] = rpc(tok, "returns_extract_metrics", {"_version_id": VA_DRAFT})
        o["sweep_overdue"] = rpc(tok, "mark_prudential_actions_overdue", {})
        o["sweep_breached"] = rpc(tok, "mark_prudential_actions_breached", {})
    tok = login("prudential"); o = out["prudential"] = {}
    for col, val in (("overall_rating", "4"), ("ratings", {"capital": 4}), ("auto_suggested_rating", "4"),
                     ("evidence_refs", [{"x": 1}]), ("return_filing_id", FA_SEALED), ("conclusion", "direct write"),
                     ("rationale", "direct write"), ("recommended_response", "direct write")):
        s, d = call("PATCH", f"/rest/v1/prudential_assessments?id=eq.{ASSESSMENT}", tok, {col: val}, "return=representation")
        o[f"direct_update_{col}"] = {"refused": d.get("code"), "message": d.get("message")} if s >= 400 else f"rows_changed={len(d or [])}"
    s, d = call("POST", "/rest/v1/prudential_assessments", tok, {"entity_id": A, "overall_rating": "1", "conclusion": "direct insert"}, "return=representation")
    o["direct_insert_with_rating"] = {"refused": d.get("code"), "message": d.get("message")} if s >= 400 else "inserted"
    s, d = call("GET", f"/rest/v1/prudential_assessments?id=eq.{ASSESSMENT}&select=overall_rating,conclusion,rationale", tok)
    o["assessment_after"] = d
    return out

def check(out):
    bad = []
    def want(cond, label):
        print(("PASS " if cond else "FAIL ") + label)
        if not cond: bad.append(label)
    e, off, vo, pr = out["entity-a"], out["officer"], out["viewonly"], out["prudential"]
    both_q = ["QA-F1-A-Q2", "QA-F1-A-Q3", "QA-F1-B-Q2", "QA-F1-B-Q3"]
    want(e["queue_v2_entities"] == [A], "RET-09 entity user: filing queue lists only own institution")
    want(e["queue_legacy"] == ["QA-F1-A-Q2", "QA-F1-A-Q3"], "RET-09 entity user: legacy queue lists only own institution")
    want(len(e["calendar_A"]) == 2 and e["calendar_B"] == [], "RET-09 entity user: reporting calendar own institution only")
    want(e["metric_series_B"] == 0 and e["new_return_options_B"] == 0, "RET-09 entity user: no metric series / new-return options for other institution")
    for fn in ("returns_filing_detail", "returns_filing_workflow_state", "returns_filing_related_cases", "returns_filing_metrics_display"):
        want(e[f"{fn}_A"] == "ok", f"RET-09 entity user: {fn} own filing readable")
        want(isinstance(e[f"{fn}_B"], dict) and e[f"{fn}_B"]["refused"] == "42501", f"RET-09 entity user: {fn} other institution refused")
    for t in ("return_filing_evidence", "return_filing_extensions", "return_overdue_events"):
        want(e[t] == [A], f"RET-09 entity user: {t} own institution only")
        want(off[t] == [A, B], f"RET-09 returns officer: {t} both institutions")
        want(vo[t] == [A, B], f"RET-09 view-only staff: {t} both institutions")
    want(off["queue_v2"] == both_q and off["queue_legacy"] == both_q, "RET-09 returns officer: queues list both institutions")
    want(len(off["calendar_A"]) == 2 and len(off["calendar_B"]) == 2, "RET-09 returns officer: calendar for both institutions")
    want(vo["queue_v2"] == both_q, "RET-09 view-only staff: queue lists both institutions")
    for p in (e, off, vo):
        want(p["validate_sealed_A"] == {"errors": 0, "warnings": 1, "can_submit": True, "sealed": True, "results_on_record": True}, "RET-10 sealed version returns stored counts")
    want(off["validate_sealed_B_no_rows"] == {"errors": 0, "warnings": 0, "can_submit": True, "sealed": True, "results_on_record": False}, "RET-10 sealed version without stored rows returns the defined shape")
    want(e["validate_sealed_B_no_rows"].get("refused") == "42501", "RET-10 entity user refused sealed results of other institution")
    want(e["validate_unsealed_B"].get("refused") == "42501", "RET-10 entity user refused recalculation for other institution")
    want(vo["validate_unsealed_B"].get("refused") == "42501", "RET-10 view-only staff refused recalculation of an unsealed version")
    for p, n in ((e, "entity user"), (off, "returns officer"), (vo, "view-only staff")):
        for k in ("extract_metrics", "sweep_overdue", "sweep_breached"):
            want(isinstance(p[k], dict) and p[k].get("refused") == "42501", f"RET-10/PRU-26 {n}: {k} refused")
    for k, v in pr.items():
        if k.startswith("direct_"):
            want(isinstance(v, dict) and v.get("refused") == "42501", f"PRU-09 {k} refused")
    # The row itself is read back with psql (see the review note); this persona may not have read scope.
    print(f"\n{'ALL PASS' if not bad else str(len(bad)) + ' FAILED'}")
    return 1 if bad else 0

if __name__ == "__main__":
    mode, path = sys.argv[1], sys.argv[2]
    if mode == "observe":
        json.dump(observe(), open(path, "w"), indent=1, sort_keys=True); print("written", path)
    else:
        sys.exit(check(json.load(open(path))))
