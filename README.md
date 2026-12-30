# AirRelay — trusted wireless file sharing

![AirRelay — project cover](portfolio-cover.svg)

[Developer portfolio](https://github.com/shreyashzatale-pro) · [All projects](https://github.com/shreyashzatale-pro?tab=repositories)

The original source is preserved in three version directories:

1. [AirRelay Trusted 4.0](AirRelay-Trusted/README.md): base install, Android share target and Mac receiver. One-time USB pairing, pinned TLS and SHA-256 verification.
2. [AirRelay Reel 4.1](AirRelay-Reel/README.md): optional native transfer shelf and animated UI upgrade. Requires Trusted or its repaired receiver.
3. [AirRelay Turbo](AirRelay-Turbo/README.md): compatible Mac-only performance and transfer-size update for the old Trusted interface. This is an alternate update; do not assume it can be layered on Reel. Follow the relevant README and backup first.

The original diagnostic repair script is preserved as `AirRelay-Trusted/repair-legacy.sh`; only use it for the matching legacy installation.

Use same private Wi-Fi or hotspot. This version uses IPv4 discovery and does not implement remote direct IPv6. Transfers preserve bytes supplied by the sending app; original media quality depends on that app. No guaranteed speed. The receiver needs an awake Mac, free storage and user-approved network access. See included validation scripts; physical device testing remains necessary.
