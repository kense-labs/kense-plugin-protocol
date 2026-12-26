// Kense Unified Plugin Protocol — Slash Command & Cashtag Trigger Parser (Zero-I/O)
namespace kplugin;

import std;
import .manifest;

const MAX_CASHTAGS: i64 = 3;

const CMD_NONE:     i32 = 0;
const CMD_CHART:    i32 = 1;
const CMD_TA:       i32 = 2;
const CMD_BACKTEST: i32 = 3;
const CMD_ALERT:    i32 = 4;
const CMD_SCAN:     i32 = 5;
const CMD_ANALYZE:  i32 = 6;
const CMD_QUOTE:    i32 = 7;
const CMD_HELP:     i32 = 8;

struct SlashTradeCmd {
    kind:      i32 = CMD_NONE,
    symbol:    u8[..32] = "",
    timeframe: u8[..16] = "1h",
    arg1:      u8[..64] = "",
    arg2:      u8[..128] = "",
    raw_args:  u8[..256] = "",
}

struct CashtagList {
    count:   i64 = 0,
    symbols: u8[..32][3] = [""; 3],
}

fn cashtag_slot_ok(count: i64) -> bool
    ensures bounded: !result || (count >= 0 && count < MAX_CASHTAGS)
    ensures complete: !(count >= 0 && count < MAX_CASHTAGS) || result
{
    count >= 0 && count < MAX_CASHTAGS
}

fn symbol_len_ok(len: i64) -> bool
    ensures bounded: !result || (len >= 2 && len <= 20)
    ensures complete: !(len >= 2 && len <= 20) || result
{
    len >= 2 && len <= 20
}

fn ascii_upper(b: u8) -> u8 {
    if b >= 'a' && b <= 'z' { return (b - 32) as u8; }
    b
}

fn is_ascii_alpha(b: u8) -> bool {
    (b >= 'A' && b <= 'Z') || (b >= 'a' && b <= 'z')
}

fn is_ascii_alnum(b: u8) -> bool {
    is_ascii_alpha(b) || (b >= '0' && b <= '9')
}

fn is_ws(b: u8) -> bool {
    b == ' ' || b == '\t' || b == '\r' || b == '\n'
}

fn is_symbol_char(b: u8) -> bool {
    is_ascii_alnum(b) || b == '-' || b == '_' || b == '/'
}

fn normalize_symbol(raw: const u8[:], out: u8[..32]&) -> bool {
    out.clear();
    var start: i64 = 0;
    if raw.len > 0 && raw[0] == '$' { start = 1; }
    var tmp: u8[..32] = "";
    for i in start..raw.len {
        let ch = raw[i];
        if !is_symbol_char(ch) { return false; }
        if ch == '/' { continue; }
        if tmp.len >= 20 { return false; }
        tmp.push(ascii_upper(ch));
    }
    if !symbol_len_ok(tmp.len) { return false; }
    var has_alpha = false;
    for i in 0..tmp.len {
        if tmp[i] >= 'A' && tmp[i] <= 'Z' { has_alpha = true; break; }
    }
    if !has_alpha { return false; }

    // Canonical shorthand expansion for common crypto spot tickers
    if tmp[..] == "BTC" { out.append("BTCUSDT"); return true; }
    if tmp[..] == "ETH" { out.append("ETHUSDT"); return true; }
    if tmp[..] == "SOL" { out.append("SOLUSDT"); return true; }
    if tmp[..] == "BNB" { out.append("BNBUSDT"); return true; }
    if tmp[..] == "XRP" { out.append("XRPUSDT"); return true; }
    if tmp[..] == "DOGE" { out.append("DOGEUSDT"); return true; }
    if tmp[..] == "AVAX" { out.append("AVAXUSDT"); return true; }
    if tmp[..] == "ADA" { out.append("ADAUSDT"); return true; }
    if tmp[..] == "LINK" { out.append("LINKUSDT"); return true; }
    if tmp[..] == "SUI" { out.append("SUIUSDT"); return true; }
    out.append(tmp[..]);
    true
}

fn is_timeframe_token(tok: const u8[:]) -> bool {
    tok == "1m" || tok == "3m" || tok == "5m" || tok == "15m" || tok == "30m"
        || tok == "1h" || tok == "2h" || tok == "4h" || tok == "6h" || tok == "12h"
        || tok == "1H" || tok == "4H" || tok == "1D" || tok == "1d"
        || tok == "1W" || tok == "1w" || tok == "1M" || tok == "D" || tok == "W"
}

fn normalize_timeframe(tok: const u8[:], out: u8[..16]&) {
    out.clear();
    if tok == "1H" { out.append("1h"); return; }
    if tok == "4H" { out.append("4h"); return; }
    if tok == "1d" || tok == "D" { out.append("1D"); return; }
    if tok == "1w" || tok == "W" { out.append("1W"); return; }
    let n = min(tok.len, 16);
    if n > 0 { out.append(tok[0..n]); } else { out.append("1h"); }
}

fn next_token(s: const u8[:], pos: i64&) -> i64, i64 {
    while pos < s.len && is_ws(s[pos]) { pos += 1; }
    let start = pos;
    while pos < s.len && !is_ws(s[pos]) { pos += 1; }
    return start, pos;
}

fn match_trade_cmd_name(tok: const u8[:]) -> i32 {
    if tok == "/chart" || tok == "chart" { return CMD_CHART; }
    if tok == "/ta" || tok == "ta" { return CMD_TA; }
    if tok == "/backtest" || tok == "backtest" { return CMD_BACKTEST; }
    if tok == "/alert" || tok == "alert" { return CMD_ALERT; }
    if tok == "/scan" || tok == "scan" { return CMD_SCAN; }
    if tok == "/analyze" || tok == "analyze" || tok == "/ai" { return CMD_ANALYZE; }
    if tok == "/quote" || tok == "quote" || tok == "/price" { return CMD_QUOTE; }
    if tok == "/trade-help" || tok == "help" { return CMD_HELP; }
    CMD_NONE
}

fn parse_slash_trade_cmd(text: const u8[:], out: SlashTradeCmd&) -> bool {
    var pos: i64 = 0;
    let s0, e0 = next_token(text, pos);
    if e0 <= s0 || text[s0] != '/' { return false; }
    let head = text[s0..e0];

    var kind = CMD_NONE;
    if head == "/trade" {
        let s1, e1 = next_token(text, pos);
        if e1 <= s1 {
            out = SlashTradeCmd { kind: CMD_HELP, .. };
            return true;
        }
        kind = match_trade_cmd_name(text[s1..e1]);
        if kind == CMD_NONE { return false; }
    } else {
        kind = match_trade_cmd_name(head);
        if kind == CMD_NONE { return false; }
    }

    var cmd = SlashTradeCmd { kind: kind, .. };
    cmd.timeframe.clear();
    cmd.timeframe.append("1h");

    // Capture trailing raw args
    var rest_start = pos;
    while rest_start < text.len && is_ws(text[rest_start]) { rest_start += 1; }
    if rest_start < text.len {
        copy_trunc_str256(cmd.raw_args, text[rest_start..text.len]);
    }

    if kind == CMD_HELP {
        out = cmd;
        return true;
    }

    if kind == CMD_SCAN {
        let sa, ea = next_token(text, pos);
        if ea > sa && is_timeframe_token(text[sa..ea]) {
            normalize_timeframe(text[sa..ea], cmd.timeframe);
        }
        copy_trunc_str32(cmd.symbol, "WATCHLIST");
        out = cmd;
        return true;
    }

    // First positional arg: symbol (default BTCUSDT if omitted)
    let ss, es = next_token(text, pos);
    if es > ss {
        if !normalize_symbol(text[ss..es], cmd.symbol) {
            // Maybe user passed timeframe directly (e.g. `/chart 4h`)
            if is_timeframe_token(text[ss..es]) {
                copy_trunc_str32(cmd.symbol, "BTCUSDT");
                normalize_timeframe(text[ss..es], cmd.timeframe);
            } else {
                return false;
            }
        }
    } else {
        copy_trunc_str32(cmd.symbol, "BTCUSDT");
    }

    // Optional timeframe or extra args
    let s2, e2 = next_token(text, pos);
    if e2 > s2 {
        let t2 = text[s2..e2];
        if is_timeframe_token(t2) {
            normalize_timeframe(t2, cmd.timeframe);
            let s3, e3 = next_token(text, pos);
            if e3 > s3 { copy_trunc_str64(cmd.arg1, text[s3..e3]); }
            let s4, e4 = next_token(text, pos);
            if e4 > s4 { copy_trunc_str128(cmd.arg2, text[s4..e4]); }
        } else {
            copy_trunc_str64(cmd.arg1, t2);
            let s3, e3 = next_token(text, pos);
            if e3 > s3 { copy_trunc_str128(cmd.arg2, text[s3..e3]); }
        }
    }

    out = cmd;
    true
}

fn extract_cashtags(text: const u8[:], out: CashtagList&) -> i64 {
    out = CashtagList { .. };
    var in_code = false;
    var i: i64 = 0;
    while i < text.len && cashtag_slot_ok(out.count) {
        if text[i] == '`' {
            in_code = !in_code;
            i += 1;
            continue;
        }
        if !in_code && text[i] == '$' {
            // Boundary check: must be start of text or preceded by whitespace/punctuation (not alnum or backslash)
            let boundary_ok = i == 0 || (!is_ascii_alnum(text[i - 1]) && text[i - 1] != '\\' && text[i - 1] != '$');
            if boundary_ok && i + 1 < text.len && is_ascii_alpha(text[i + 1]) {
                var j = i + 1;
                while j < text.len && is_symbol_char(text[j]) && (j - (i + 1)) < 20 {
                    j += 1;
                }
                let raw_sym = text[(i + 1)..j];
                var norm: u8[..32] = "";
                if normalize_symbol(raw_sym, norm) {
                    var dup = false;
                    for k in 0..out.count {
                        if out.symbols[k][..] == norm[..] { dup = true; break; }
                    }
                    if !dup && cashtag_slot_ok(out.count) {
                        copy_trunc_str32(out.symbols[out.count], norm[..]);
                        out.count += 1;
                    }
                }
                i = j;
                continue;
            }
        }
        i += 1;
    }
    out.count
}
