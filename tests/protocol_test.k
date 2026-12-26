import kense_plugin_protocol from "..";

fn test_manifest_roundtrip_and_validation() {
    assert(kplugin::validate_plugin_id("kense.ktrade"));
    assert(kplugin::validate_plugin_id("acme.alpha-1_beta"));
    assert(!kplugin::validate_plugin_id(""));
    assert(!kplugin::validate_plugin_id("KTrade"));
    assert(!kplugin::validate_plugin_id("kense..ktrade"));
    assert(!kplugin::validate_plugin_id("kense.ktrade."));

    let m = kplugin::default_ktrade_manifest("http://127.0.0.1:9010");
    assert(kplugin::manifest_supports_host(m, kplugin::HOST_KCHAT));
    assert(kplugin::manifest_supports_host(m, kplugin::HOST_KSTUDIO));
    assert(kplugin::manifest_has_permission(m, "gpu.surface.embed"));
    assert(!kplugin::manifest_has_permission(m, "orders.live_execute"));

    var raw: u8[>..] = [];
    kplugin::encode_manifest_json(m, raw);
    var m2 = kplugin::PluginManifest { .. };
    assert(kplugin::parse_manifest_json(raw[..], m2));
    assert(m2.plugin_id[..] == "kense.ktrade");
    assert(m2.supports_kchat && m2.supports_kstudio && m2.gpu_surface);
    assert(m2.command_count == 7 && m2.perm_count == 5);
}

fn test_card_envelope_and_deeplink_roundtrip() {
    var env = kplugin::PluginCardEnvelope { generated_at_ms: 1700000000000, .. };
    kplugin::copy_trunc_str96(env.title, "BTCUSDT 1h Technical Snapshot");
    kplugin::copy_trunc_str128(env.subtitle, "RSI(14) 61.4 | MACD Bullish");
    kplugin::copy_trunc_str256(env.summary, "Price holds above EMA21 with expanding volume.");
    assert(kplugin::card_add_metric(env, "Price", "94210.50", kplugin::TONE_BULL));
    assert(kplugin::card_add_metric(env, "RSI(14)", "61.4", kplugin::TONE_NEUTRAL));
    assert(kplugin::card_add_action(env, "open_chart", "Open Chart", "open_chart", "BTCUSDT:1h"));
    assert(kplugin::card_add_action(env, "open_ide", "Open in KStudio", "open_kstudio", "kense-trade://open?symbol=BTCUSDT&tf=1h"));
    assert(kplugin::recipe_add_indicator(env.recipe, "ema"));
    assert(kplugin::recipe_add_indicator(env.recipe, "rsi"));
    assert(!kplugin::recipe_add_indicator(env.recipe, "rsi")); // dedup

    var wire: u8[>..] = [];
    assert(kplugin::encode_card_envelope(env, wire));
    assert(wire.len <= kplugin::MAX_CARD_WIRE_BYTES);

    var dec = kplugin::PluginCardEnvelope { .. };
    assert(kplugin::decode_card_envelope(wire[..], dec));
    assert(dec.plugin_id[..] == "kense.ktrade");
    assert(dec.metric_count == 2 && dec.action_count == 2);
    assert(dec.recipe.symbol[..] == "BTCUSDT" && dec.recipe.indicator_count == 2);

    // Reject oversized card payloads fail-closed
    var big: u8[>..] = [];
    for _ in 0..(kplugin::MAX_CARD_WIRE_BYTES + 16) { big.push(' '); }
    var dummy = kplugin::PluginCardEnvelope { .. };
    assert(!kplugin::decode_card_envelope(big[..], dummy));

    // Deep-link round-trip
    var link: u8[>..] = [];
    kplugin::encode_trade_deeplink(env.recipe, link);
    var rec2 = kplugin::TradeRecipe { .. };
    assert(kplugin::decode_trade_deeplink(link[..], rec2));
    assert(rec2.symbol[..] == "BTCUSDT" && rec2.timeframe[..] == "1h" && rec2.indicator_count == 2);
}

fn test_triggers_slash_and_cashtags() {
    var cmd = kplugin::SlashTradeCmd { .. };
    assert(kplugin::parse_slash_trade_cmd("/chart btc 4h rsi,macd", cmd));
    assert(cmd.kind == kplugin::CMD_CHART && cmd.symbol[..] == "BTCUSDT" && cmd.timeframe[..] == "4h" && cmd.arg1[..] == "rsi,macd");

    assert(kplugin::parse_slash_trade_cmd("/trade backtest eth-perp 1h ema_cross", cmd));
    assert(cmd.kind == kplugin::CMD_BACKTEST && cmd.symbol[..] == "ETH-PERP" && cmd.timeframe[..] == "1h" && cmd.arg1[..] == "ema_cross");

    assert(kplugin::parse_slash_trade_cmd("/alert sol above 180.5", cmd));
    assert(cmd.kind == kplugin::CMD_ALERT && cmd.symbol[..] == "SOLUSDT" && cmd.arg1[..] == "above" && cmd.arg2[..] == "180.5");

    assert(!kplugin::parse_slash_trade_cmd("hello world", cmd));

    var tags = kplugin::CashtagList { .. };
    let n = kplugin::extract_cashtags("Watching $btc, $100 budget, `$SOL` ignored, plus $ETH-PERP and $btc again, $AVAX, $LINK", tags);
    assert(n == 3);
    assert(tags.symbols[0][..] == "BTCUSDT");
    assert(tags.symbols[1][..] == "ETH-PERP");
    assert(tags.symbols[2][..] == "AVAXUSDT");
}
