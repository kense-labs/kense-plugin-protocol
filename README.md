# kense-plugin-protocol

Zero-I/O pure-K unified plugin protocol shared across **KChat** and **KStudio**:
- `kplugin/manifest.k`: `PluginManifest` schema, host capability negotiation (`kchat` / `kstudio`), formally verified plugin ID validation.
- `kplugin/card_envelope.k`: `PluginCardEnvelope` (strictly `<= 3584` wire bytes for KChat's 4096B message limit), `TradeRecipe`, and `kense-trade://open?...` deep-link codec.
- `kplugin/triggers.k`: `/chart`, `/ta`, `/backtest`, `/alert`, `/scan`, `/analyze`, `/quote` slash-command parser and `$CASHTAG` extractor (max 3 per message, skips code blocks & numeric prices).
