// Kense Unified Plugin Protocol — Plugin Manifest & Capability Validation (Zero-I/O)
namespace kplugin;

import std;
import json;

const PROTOCOL_VERSION: const u8[:] = "1.0";
const HOST_KCHAT:       const u8[:] = "kchat";
const HOST_KSTUDIO:     const u8[:] = "kstudio";

const MAX_PLUGIN_ID_LEN: i64 = 64;
const MAX_COMMANDS:      i64 = 16;
const MAX_PERMS:         i64 = 16;

struct PluginCommandSpec {
    name:        u8[..32] = "",
    description: u8[..96] = "",
    usage:       u8[..96] = "",
    read_only:   bool = true,
}

struct PluginManifest {
    schema_version:  u8[..16] = "1.0",
    plugin_id:       u8[..64] = "",
    name:            u8[..64] = "",
    version:         u8[..24] = "0.1.0",
    publisher:       u8[..48] = "kense-labs",
    description:     u8[..160] = "",
    endpoint_url:    u8[..160] = "",
    supports_kchat:  bool = false,
    supports_kstudio:bool = false,
    cashtag_enabled: bool = false,
    gpu_surface:     bool = false,
    command_count:   i64 = 0,
    commands:        PluginCommandSpec[16] = [PluginCommandSpec { .. }; 16],
    perm_count:      i64 = 0,
    permissions:     u8[..48][16] = [""; 16],
}

fn plugin_id_len_valid(len: i64) -> bool
    ensures bounded: !result || (len >= 1 && len <= MAX_PLUGIN_ID_LEN)
    ensures complete: !(len >= 1 && len <= MAX_PLUGIN_ID_LEN) || result
{
    len >= 1 && len <= MAX_PLUGIN_ID_LEN
}

fn is_plugin_id_first_char(b: u8) -> bool
    ensures lower_alpha: !result || (b >= 'a' && b <= 'z')
    ensures complete: !(b >= 'a' && b <= 'z') || result
{
    b >= 'a' && b <= 'z'
}

fn is_plugin_id_char(b: u8) -> bool
    ensures allowed: !result || ((b >= 'a' && b <= 'z') || (b >= '0' && b <= '9') || b == '.' || b == '-' || b == '_')
{
    (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9') || b == '.' || b == '-' || b == '_'
}

fn validate_plugin_id(id: const u8[:]) -> bool {
    if !plugin_id_len_valid(id.len) { return false; }
    if !is_plugin_id_first_char(id[0]) { return false; }
    var prev_dot = false;
    for i in 0..id.len {
        let ch = id[i];
        if !is_plugin_id_char(ch) { return false; }
        if ch == '.' {
            if prev_dot || i + 1 == id.len { return false; }
            prev_dot = true;
        } else {
            prev_dot = false;
        }
    }
    true
}

fn manifest_supports_host(m: const PluginManifest&, host: const u8[:]) -> bool {
    if host == HOST_KCHAT { return m.supports_kchat; }
    if host == HOST_KSTUDIO { return m.supports_kstudio; }
    false
}

fn manifest_has_permission(m: const PluginManifest&, perm: const u8[:]) -> bool {
    let n = clamp(m.perm_count, 0, MAX_PERMS);
    for i in 0..n {
        if m.permissions[i][..] == perm { return true; }
    }
    false
}

fn copy_trunc_str16(dst: u8[..16]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 16);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str24(dst: u8[..24]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 24);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str32(dst: u8[..32]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 32);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str48(dst: u8[..48]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 48);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str64(dst: u8[..64]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 64);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str96(dst: u8[..96]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 96);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str128(dst: u8[..128]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 128);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str160(dst: u8[..160]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 160);
    if n > 0 { dst.append(src[0..n]); }
}

fn copy_trunc_str256(dst: u8[..256]&, src: const u8[:]) {
    dst.clear();
    let n = min(src.len, 256);
    if n > 0 { dst.append(src[0..n]); }
}

fn encode_manifest_json(m: const PluginManifest&, out: u8[>..]&) {
    out.clear();
    out.append("{\"schemaVersion\":");
    json::format_string(out, m.schema_version[..]);
    out.append(",\"pluginId\":");
    json::format_string(out, m.plugin_id[..]);
    out.append(",\"name\":");
    json::format_string(out, m.name[..]);
    out.append(",\"version\":");
    json::format_string(out, m.version[..]);
    out.append(",\"publisher\":");
    json::format_string(out, m.publisher[..]);
    out.append(",\"description\":");
    json::format_string(out, m.description[..]);
    out.append(",\"endpointUrl\":");
    json::format_string(out, m.endpoint_url[..]);
    out.append(",\"hosts\":[");
    var hf = true;
    if m.supports_kchat { out.append("\"kchat\""); hf = false; }
    if m.supports_kstudio {
        if !hf { out.push(','); }
        out.append("\"kstudio\"");
    }
    out.append("],\"cashtagEnabled\":");
    if m.cashtag_enabled { out.append("true"); } else { out.append("false"); }
    out.append(",\"gpuSurface\":");
    if m.gpu_surface { out.append("true"); } else { out.append("false"); }
    out.append(",\"commands\":[");
    let cc = clamp(m.command_count, 0, MAX_COMMANDS);
    for i in 0..cc {
        if i > 0 { out.push(','); }
        out.append("{\"name\":");
        json::format_string(out, m.commands[i].name[..]);
        out.append(",\"description\":");
        json::format_string(out, m.commands[i].description[..]);
        out.append(",\"usage\":");
        json::format_string(out, m.commands[i].usage[..]);
        out.append(",\"readOnly\":");
        if m.commands[i].read_only { out.append("true"); } else { out.append("false"); }
        out.push('}');
    }
    out.append("],\"permissions\":[");
    let pc = clamp(m.perm_count, 0, MAX_PERMS);
    for i in 0..pc {
        if i > 0 { out.push(','); }
        json::format_string(out, m.permissions[i][..]);
    }
    out.append("]}");
}

fn parse_manifest_json(raw: const u8[:], out: PluginManifest&) -> bool {
    var nodes: json::Node[>..] = [];
    var decoded: u8[>..] = [];
    let root, _ = json::parse(raw, nodes, decoded);
    guard root else { return false; }

    let pid, pid_ok = json::as_string(json::member(root, "pluginId"));
    if !pid_ok || !validate_plugin_id(pid) { return false; }
    let nm, nm_ok = json::as_string(json::member(root, "name"));
    if !nm_ok || nm.len == 0 { return false; }

    var m = PluginManifest { .. };
    copy_trunc_str64(m.plugin_id, pid);
    copy_trunc_str64(m.name, nm);

    let sv, sv_ok = json::as_string(json::member(root, "schemaVersion"));
    if sv_ok && sv.len > 0 { copy_trunc_str16(m.schema_version, sv); }
    let ver, ver_ok = json::as_string(json::member(root, "version"));
    if ver_ok && ver.len > 0 { copy_trunc_str24(m.version, ver); }
    let pub, pub_ok = json::as_string(json::member(root, "publisher"));
    if pub_ok && pub.len > 0 { copy_trunc_str48(m.publisher, pub); }
    let desc, desc_ok = json::as_string(json::member(root, "description"));
    if desc_ok { copy_trunc_str160(m.description, desc); }
    let ep, ep_ok = json::as_string(json::member(root, "endpointUrl"));
    if ep_ok { copy_trunc_str160(m.endpoint_url, ep); }

    let ct, ct_ok = json::as_bool(json::member(root, "cashtagEnabled"));
    if ct_ok { m.cashtag_enabled = ct; }
    let gs, gs_ok = json::as_bool(json::member(root, "gpuSurface"));
    if gs_ok { m.gpu_surface = gs; }

    let hosts = json::member(root, "hosts");
    if hosts {
        var it = hosts.first;
        while it {
            let hs, hs_ok = json::as_string(it);
            if hs_ok {
                if hs == HOST_KCHAT { m.supports_kchat = true; }
                else if hs == HOST_KSTUDIO { m.supports_kstudio = true; }
            }
            it .= it.next;
        }
    }

    let cmds = json::member(root, "commands");
    if cmds {
        var it = cmds.first;
        while it && m.command_count < MAX_COMMANDS {
            let cn, cn_ok = json::as_string(json::member(it, "name"));
            if cn_ok && cn.len > 0 {
                var spec = PluginCommandSpec { .. };
                copy_trunc_str32(spec.name, cn);
                let cd, cd_ok = json::as_string(json::member(it, "description"));
                if cd_ok { copy_trunc_str96(spec.description, cd); }
                let cu, cu_ok = json::as_string(json::member(it, "usage"));
                if cu_ok { copy_trunc_str96(spec.usage, cu); }
                let ro, ro_ok = json::as_bool(json::member(it, "readOnly"));
                if ro_ok { spec.read_only = ro; }
                m.commands[m.command_count] = spec;
                m.command_count += 1;
            }
            it .= it.next;
        }
    }

    let perms = json::member(root, "permissions");
    if perms {
        var it = perms.first;
        while it && m.perm_count < MAX_PERMS {
            let ps, ps_ok = json::as_string(it);
            if ps_ok && ps.len > 0 {
                copy_trunc_str48(m.permissions[m.perm_count], ps);
                m.perm_count += 1;
            }
            it .= it.next;
        }
    }

    out = m;
    true
}

fn default_ktrade_manifest(endpoint_url: const u8[:] = "http://127.0.0.1:9010") -> PluginManifest {
    var m = PluginManifest {
        supports_kchat: true,
        supports_kstudio: true,
        cashtag_enabled: true,
        gpu_surface: true,
        ..
    };
    copy_trunc_str16(m.schema_version, PROTOCOL_VERSION);
    copy_trunc_str64(m.plugin_id, "kense.ktrade");
    copy_trunc_str64(m.name, "KTrade Analytics");
    copy_trunc_str24(m.version, "1.0.0");
    copy_trunc_str48(m.publisher, "kense-labs");
    copy_trunc_str160(m.description, "Pure-K GPU financial charting, 78 indicators, Pine sandbox backtesting, alerts & verified AI analysis for KChat and KStudio.");
    copy_trunc_str160(m.endpoint_url, endpoint_url);

    let names: const u8[:][7] = ["/chart", "/ta", "/backtest", "/alert", "/scan", "/analyze", "/quote"];
    let descs: const u8[:][7] = [
        "Open interactive GPU candlestick chart & card",
        "Compute technical indicators (RSI, MACD, BB, EMA, VPVR)",
        "Run sandboxed Pine strategy backtest",
        "Manage idempotent price/indicator alerts",
        "Scan watchlist symbols for momentum/breakouts",
        "Generate zero-hallucination AI market analysis",
        "Fetch real-time market quote",
    ];
    let usages: const u8[:][7] = [
        "/chart <SYMBOL> [TF] [IND...]",
        "/ta <SYMBOL> [TF] [IND...]",
        "/backtest <SYMBOL> [TF] [STRATEGY]",
        "/alert <SYMBOL> <above|below> <PRICE>",
        "/scan [TF]",
        "/analyze <SYMBOL> [TF]",
        "/quote <SYMBOL>",
    ];
    for i in 0..7 {
        copy_trunc_str32(m.commands[i].name, names[i]);
        copy_trunc_str96(m.commands[i].description, descs[i]);
        copy_trunc_str96(m.commands[i].usage, usages[i]);
        m.commands[i].read_only = true;
    }
    m.command_count = 7;

    let perms: const u8[:][5] = [
        "market.read",
        "card.publish",
        "stream.publish",
        "gpu.surface.embed",
        "ide.pine.backtest",
    ];
    for i in 0..5 {
        copy_trunc_str48(m.permissions[i], perms[i]);
    }
    m.perm_count = 5;
    m
}
