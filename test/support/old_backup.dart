// A backup file as the old Force Fastener app (v1.1, before the 1 Dec 2026 prices) saved it:
// prices in rupees, only drywall and chipboard, a Bill customer with a special rate.

const oldBackupJson = '''
{
  "app": "force-fastener-rates",
  "kind": "backup",
  "v": 1,
  "savedAt": "2026-11-20T09:30:00.000Z",
  "data": {
    "app": "force-fastener-rates",
    "v": 2,
    "settings": {"rounding": 1, "bizName": "Force Fastener", "contact": "98250 00000 · Rajkot", "footer": "", "listDate": "2026-11-01", "lastBackup": 0, "changedAt": 1763600000000},
    "lists": [{"id": "regular", "name": "Regular", "gst": 0}, {"id": "bill", "name": "Bill", "gst": 0}],
    "cats": [
      {"id": "drywall", "name": "Drywall Screw", "variants": [{"id": "nickel", "name": "Nickel"}, {"id": "black", "name": "Black"}, {"id": "antique", "name": "Antique"}]},
      {"id": "chipboard", "name": "Chipboard Screw", "variants": [{"id": "zinc", "name": "Zinc"}]}
    ],
    "products": [
      {"id": "dw-6x25", "cat": "drywall", "size": "6x25", "pcs": 1000, "kg": 1.2, "price": {"regular": {"nickel": 199, "black": 180, "antique": 270}, "bill": {"nickel": 190}}},
      {"id": "cb-4x16", "cat": "chipboard", "size": "4x16", "pcs": 1000, "kg": 0.9, "price": {"regular": {"zinc": 175.5}}}
    ],
    "seeded": ["drywall", "chipboard"],
    "customers": [
      {"id": "cust-a1", "name": "Patel Hardware", "phone": "98250 11111", "note": "Rajkot", "list": "bill", "disc": {"type": "pct", "value": "5+2", "dir": "down"}, "special": {"bill": {"dw-6x25|black": 172.5}}, "lastUsed": 1763600000000},
      {"id": "cust-a2", "name": "Shah Traders", "phone": "", "note": "", "list": "regular", "disc": {"type": "amt", "value": "10", "dir": "up"}, "special": {}, "lastUsed": 0}
    ]
  }
}
''';
