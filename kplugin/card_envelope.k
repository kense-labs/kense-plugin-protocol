// Kense Unified Plugin Protocol — PluginCardEnvelope, TradeRecipe & Deep-Link Codec (Zero-I/O)
namespace kplugin;

import std;
import json;
import .manifest;
import .triggers;

const CARD_SCHEMA_V1:        i32 = 1;
const MAX_CARD_WIRE_BYTES:   i64 = 3584; // Strictly under KChat 4096B DownMsgPb.msg_content cap
const MAX_CARD_METRICS:      i64 = 6;
const MAX_CARD_ACTIONS:      i64 = 4;
const MAX_RECIPE_INDICATORS: i64 = 6;

const TONE_NEUTRAL: i32 = 0;
const TONE_BULL:    i32 = 1;
const TONE_BEAR:    i32 = 2;
const TONE_WARN:    i32 = 3;

struct CardMetric {
    label: u8[..24] = "",
    value: u8[..32] = "",
    tone:  i32 = TONE_NEUTRAL,
}

struct CardAction {
    id:      u8[..24] = "",
    label:   u8[..32] = "",
    kind:    u8[..24] = "",
    payload: u8[..128] = "",
}

struct TradeRecipe {
    symbol:          u8[..32] = "BTCUSDT",
    timeframe:       u8[..16] = "1h",
    provider:        u8[..24] = "auto",
    price_style:     u8[..24] = "candles",
    theme:           u8[..16] = "dark",
    indicator_count: i64 = 0,
    indicators:      u8[..32][6] = [""; 6],
    pine_script_ref: u8[..128] = "",
    drawing_ref:     u8[..128] = "",
    replay_bar_ms:   i64 = 0,
}

struct PluginCardEnvelope {
    version:         i32 = CARD_SCHEMA_V1,
    plugin_id:       u8[..64] = "kense.ktrade",
    card_type:       u8[..32] = "trade.chart",
    title:           u8[..96] = "",
    subtitle:        u8[..128] = "",
    summary:         u8[..256] = "",
    source_badge:    u8[..32] = "DEMO FIXTURE",
    snapshot_url:    u8[..160] = "",
    generated_at_ms: i64 = 0,
    metric_count:    i64 = 0,
    metrics:         CardMetric[6] = [CardMetric { .. }; 6],
    action_count:    i64 = 0,
    actions:         CardAction[4] = [CardAction { .. }; 4],
    recipe:          TradeRecipe = TradeRecipe { .. },
}

fn card_wire_len_valid(len: i64) -> bool
    ensures bounded: !result || (len >= 2 && len <= MAX_CARD_WIRE_BYTES)
    ensures complete: !(len >= 2 && len <= MAX_CARD_WIRE_BYTES) || result
{
    len >= 2 && len <= MAX_CARD_WIRE_BYTES
}

fn recipe_indicator_slot_ok(count: i64) -> bool
    ensures bounded: !result || (count >= 0 && count < MAX_RECIPE_INDICATORS)
    ensures complete: !(count >= 0 && count < MAX_RECIPE_INDICATORS) || result
{
    count >= 0 && count < MAX_RECIPE_INDICATORS
}

fn clamp_utf8_prefix_len(len: i64, cap: i64) -> i64
    requires non_neg: len >= 0 && cap >= 0
    ensures bounded: result >= 0 && result <= len && result <= cap
{
    if len <= cap { len } else { cap }
}

fn utf8_safe_prefix_len(s: const u8[:], cap: i64) -> i64 {
    if cap <= 0 { return 0; }
    var n = clamp_utf8_prefix_len(s.len, cap);
    // Do not split a multi-byte UTF-8 sequence (continuation bytes are 0b10xxxxxx = 0x80..0xBF)
    while n > 0 && n < s.len && (s[n] & 0xC0) == 0x80 {
        n -= 1;
    }
    n
}

fn recipe_add_indicator(r: TradeRecipe&, spec_id: const u8[:]) -> bool {
    if spec_id.len == 0 || !recipe_indicator_slot_ok(r.indicator_count) { return false; }
    for i in 0..r.indicator_count {
        if r.indicators[i][..] == spec_id { return false; }
    }
    copy_trunc_str32(r.indicators[r.indicator_count], spec_id);
    r.indicator_count += 1;
    true
}

fn card_add_metric(env: PluginCardEnvelope&, label: const u8[:], value: const u8[:], tone: i32 = TONE_NEUTRAL) -> bool {
    if env.metric_count < 0 || env.metric_count >= MAX_CARD_METRICS { return false; }
    var m = CardMetric { tone: tone, .. };
    copy_trunc_str24(m.label, label);
    copy_trunc_str32(m.value, value);
    env.metrics[env.metric_count] = m;
    env.metric_count += 1;
    true
}

fn card_add_action(env: PluginCardEnvelope&, id: const u8[:], label: const u8[:], kind: const u8[:], payload: const u8[:]) -> bool {
    if env.action_count < 0 || env.action_count >= MAX_CARD_ACTIONS { return false; }
    var a = CardAction { .. };
    copy_trunc_str24(a.id, id);
    copy_trunc_str32(a.label, label);
    copy_trunc_str24(a.kind, kind);
    copy_trunc_str128(a.payload, payload);
    env.actions[env.action_count] = a;
    env.action_count += 1;
    true
}

fn append_recipe_json(r: const TradeRecipe&, out: u8[>..]&) {
    out.append("{\"symbol\":");
    json::format_string(out, r.symbol[..]);
    out.append(",\"tf\":");
    json::format_string(out, r.timeframe[..]);
    out.append(",\"provider\":");
    json::format_string(out, r.provider[..]);
    out.append(",\"priceStyle\":");
    json::format_string(out, r.price_style[..]);
    out.append(",\"theme\":");
    json::format_string(out, r.theme[..]);
    out.append(",\"indicators\":[");
    let ic = clamp(r.indicator_count, 0, MAX_RECIPE_INDICATORS);
    for i in 0..ic {
        if i > 0 { out.push(','); }
        json::format_string(out, r.indicators[i][..]);
    }
    out.append("],\"pineRef\":");
    json::format_string(out, r.pine_script_ref[..]);
    out.append(",\"drawingRef\":");
    json::format_string(out, r.drawing_ref[..]);
    out.append(",\"replayBarMs\":");
    format(out, r.replay_bar_ms);
    out.push('}');
}

fn encode_trade_recipe_json(r: const TradeRecipe&, out: u8[>..]&) {
    out.clear();
    append_recipe_json(r, out);
}

fn decode_recipe_node(node: json::Node?, out: TradeRecipe&) -> bool {
    guard node else { return false; }
    var r = TradeRecipe { .. };
    let sym, sym_ok = json::as_string(json::member(node, "symbol"));
    if !sym_ok || sym.len == 0 { return false; }
    if !normalize_symbol(sym, r.symbol) {
        copy_trunc_str32(r.symbol, sym);
    }
    let tf, tf_ok = json::as_string(json::member(node, "tf"));
    if tf_ok && tf.len > 0 { normalize_timeframe(tf, r.timeframe); }
    let prov, prov_ok = json::as_string(json::member(node, "provider"));
    if prov_ok && prov.len > 0 { copy_trunc_str24(r.provider, prov); }
    let ps, ps_ok = json::as_string(json::member(node, "priceStyle"));
    if ps_ok && ps.len > 0 { copy_trunc_str24(r.price_style, ps); }
    let th, th_ok = json::as_string(json::member(node, "theme"));
    if th_ok && th.len > 0 { copy_trunc_str16(r.theme, th); }
    let pr, pr_ok = json::as_string(json::member(node, "pineRef"));
    if pr_ok { copy_trunc_str128(r.pine_script_ref, pr); }
    let dr, dr_ok = json::as_string(json::member(node, "drawingRef"));
    if dr_ok { copy_trunc_str128(r.drawing_ref, dr); }
    let rm, rm_ok = json::as_i64(json::member(node, "replayBarMs"));
    if rm_ok && rm >= 0 { r.replay_bar_ms = rm; }

    let inds = json::member(node, "indicators");
    if inds {
        var it = inds.first;
        while it && recipe_indicator_slot_ok(r.indicator_count) {
            let s, s_ok = json::as_string(it);
            if s_ok && s.len > 0 {
                let _ = recipe_add_indicator(r, s);
            }
            it .= it.next;
        }
    }
    out = r;
    true
}

fn decode_trade_recipe_json(raw: const u8[:], out: TradeRecipe&) -> bool {
    if raw.len < 2 || raw.len > MAX_CARD_WIRE_BYTES { return false; }
    var nodes: json::Node[>..] = [];
    var decoded: u8[>..] = [];
    let root, _ = json::parse(raw, nodes, decoded);
    guard root else { return false; }
    decode_recipe_node(root, out)
}

fn encode_card_envelope_with_cap(env: const PluginCardEnvelope&, summary_cap: i64, include_actions: bool, out: u8[>..]&) {
    out.clear();
    out.append("{\"v\":");
    format(out, env.version);
    out.append(",\"pluginId\":");
    json::format_string(out, env.plugin_id[..]);
    out.append(",\"cardType\":");
    json::format_string(out, env.card_type[..]);
    out.append(",\"title\":");
    json::format_string(out, env.title[..]);
    out.append(",\"subtitle\":");
    json::format_string(out, env.subtitle[..]);
    out.append(",\"summary\":");
    let sn = utf8_safe_prefix_len(env.summary[..], summary_cap);
    json::format_string(out, env.summary[0..sn]);
    out.append(",\"sourceBadge\":");
    json::format_string(out, env.source_badge[..]);
    out.append(",\"snapshotUrl\":");
    json::format_string(out, env.snapshot_url[..]);
    out.append(",\"generatedAtMs\":");
    format(out, env.generated_at_ms);

    out.append(",\"metrics\":[");
    let mc = clamp(env.metric_count, 0, MAX_CARD_METRICS);
    for i in 0..mc {
        if i > 0 { out.push(','); }
        out.append("{\"l\":");
        json::format_string(out, env.metrics[i].label[..]);
        out.append(",\"v\":");
        json::format_string(out, env.metrics[i].value[..]);
        out.append(",\"t\":");
        format(out, env.metrics[i].tone);
        out.push('}');
    }

    out.append("],\"actions\":[");
    if include_actions {
        let ac = clamp(env.action_count, 0, MAX_CARD_ACTIONS);
        for i in 0..ac {
            if i > 0 { out.push(','); }
            out.append("{\"id\":");
            json::format_string(out, env.actions[i].id[..]);
            out.append(",\"label\":");
            json::format_string(out, env.actions[i].label[..]);
            out.append(",\"kind\":");
            json::format_string(out, env.actions[i].kind[..]);
            out.append(",\"payload\":");
            json::format_string(out, env.actions[i].payload[..]);
            out.push('}');
        }
    }

    out.append("],\"recipe\":");
    append_recipe_json(env.recipe, out);
    out.push('}');
}

fn encode_card_envelope(env: const PluginCardEnvelope&, out: u8[>..]&) -> bool {
    if !validate_plugin_id(env.plugin_id[..]) || env.card_type.len == 0 { return false; }
    encode_card_envelope_with_cap(env, env.summary.len, true, out);
    if card_wire_len_valid(out.len) { return true; }
    // Graceful progressive trimming to stay strictly <= 3584 wire bytes while preserving valid JSON + recipe
    encode_card_envelope_with_cap(env, 96, true, out);
    if card_wire_len_valid(out.len) { return true; }
    encode_card_envelope_with_cap(env, 64, false, out);
    card_wire_len_valid(out.len)
}

fn decode_card_envelope(raw: const u8[:], out: PluginCardEnvelope&) -> bool {
    if !card_wire_len_valid(raw.len) { return false; }
    var nodes: json::Node[>..] = [];
    var decoded: u8[>..] = [];
    let root, _ = json::parse(raw, nodes, decoded);
    guard root else { return false; }

    let v, v_ok = json::as_i64(json::member(root, "v"));
    if !v_ok || v != CARD_SCHEMA_V1 { return false; }
    let pid, pid_ok = json::as_string(json::member(root, "pluginId"));
    if !pid_ok || !validate_plugin_id(pid) { return false; }
    let ct, ct_ok = json::as_string(json::member(root, "cardType"));
    if !ct_ok || ct.len == 0 { return false; }

    var env = PluginCardEnvelope { version: v as i32, .. };
    copy_trunc_str64(env.plugin_id, pid);
    copy_trunc_str32(env.card_type, ct);

    let title, title_ok = json::as_string(json::member(root, "title"));
    if title_ok { copy_trunc_str96(env.title, title); }
    let sub, sub_ok = json::as_string(json::member(root, "subtitle"));
    if sub_ok { copy_trunc_str128(env.subtitle, sub); }
    let sum, sum_ok = json::as_string(json::member(root, "summary"));
    if sum_ok { copy_trunc_str256(env.summary, sum); }
    let sb, sb_ok = json::as_string(json::member(root, "sourceBadge"));
    if sb_ok { copy_trunc_str32(env.source_badge, sb); }
    let su, su_ok = json::as_string(json::member(root, "snapshotUrl"));
    if su_ok { copy_trunc_str160(env.snapshot_url, su); }
    let gm, gm_ok = json::as_i64(json::member(root, "generatedAtMs"));
    if gm_ok && gm >= 0 { env.generated_at_ms = gm; }

    let metrics = json::member(root, "metrics");
    if metrics {
        var it = metrics.first;
        while it && env.metric_count < MAX_CARD_METRICS {
            let ml, ml_ok = json::as_string(json::member(it, "l"));
            let mv, mv_ok = json::as_string(json::member(it, "v"));
            let mt, mt_ok = json::as_i64(json::member(it, "t"));
            if ml_ok && mv_ok {
                let _ = card_add_metric(env, ml, mv, if mt_ok { mt as i32 } else { TONE_NEUTRAL });
            }
            it .= it.next;
        }
    }

    let actions = json::member(root, "actions");
    if actions {
        var it = actions.first;
        while it && env.action_count < MAX_CARD_ACTIONS {
            let aid, aid_ok = json::as_string(json::member(it, "id"));
            let al, al_ok = json::as_string(json::member(it, "label"));
            let ak, ak_ok = json::as_string(json::member(it, "kind"));
            let ap, ap_ok = json::as_string(json::member(it, "payload"));
            if aid_ok && al_ok && ak_ok {
                let _ = card_add_action(env, aid, al, ak, if ap_ok { ap } else { "" });
            }
            it .= it.next;
        }
    }

    let rec = json::member(root, "recipe");
    if rec {
        let _ = decode_recipe_node(rec, env.recipe);
    }

    out = env;
    true
}

// Deep-link codec: `kense-trade://open?symbol=BTCUSDT&tf=1h&ind=rsi,macd&pine=...&draw=...`
fn encode_trade_deeplink(r: const TradeRecipe&, out: u8[>..]&) {
    out.clear();
    out.append("kense-trade://open?symbol=");
    out.append(r.symbol[..]);
    out.append("&tf=");
    out.append(r.timeframe[..]);
    if r.provider.len > 0 && r.provider[..] != "auto" {
        out.append("&provider=");
        out.append(r.provider[..]);
    }
    let ic = clamp(r.indicator_count, 0, MAX_RECIPE_INDICATORS);
    if ic > 0 {
        out.append("&ind=");
        for i in 0..ic {
            if i > 0 { out.push(','); }
            out.append(r.indicators[i][..]);
        }
    }
    if r.pine_script_ref.len > 0 {
        out.append("&pine=");
        out.append(r.pine_script_ref[..]);
    }
    if r.drawing_ref.len > 0 {
        out.append("&draw=");
        out.append(r.drawing_ref[..]);
    }
}

fn decode_trade_deeplink(url: const u8[:], out: TradeRecipe&) -> bool {
    let prefix = "kense-trade://open?";
    if url.len <= prefix.len { return false; }
    for i in 0..prefix.len {
        if url[i] != prefix[i] { return false; }
    }
    var r = TradeRecipe { .. };
    var has_sym = false;
    var pos = prefix.len;
    while pos < url.len {
        var amp = pos;
        while amp < url.len && url[amp] != '&' { amp += 1; }
        let pair = url[pos..amp];
        var eq: i64 = -1;
        for j in 0..pair.len {
            if pair[j] == '=' { eq = j; break; }
        }
        if eq > 0 {
            let k = pair[0..eq];
            let v = pair[(eq + 1)..pair.len];
            if k == "symbol" && v.len > 0 {
                if normalize_symbol(v, r.symbol) { has_sym = true; }
            } else if k == "tf" && v.len > 0 {
                normalize_timeframe(v, r.timeframe);
            } else if k == "provider" && v.len > 0 {
                copy_trunc_str24(r.provider, v);
            } else if k == "pine" {
                copy_trunc_str128(r.pine_script_ref, v);
            } else if k == "draw" {
                copy_trunc_str128(r.drawing_ref, v);
            } else if k == "ind" && v.len > 0 {
                var ip: i64 = 0;
                while ip < v.len && recipe_indicator_slot_ok(r.indicator_count) {
                    var cm = ip;
                    while cm < v.len && v[cm] != ',' { cm += 1; }
                    if cm > ip {
                        let _ = recipe_add_indicator(r, v[ip..cm]);
                    }
                    ip = cm + 1;
                }
            }
        }
        pos = amp + 1;
    }
    if !has_sym { return false; }
    out = r;
    true
}
