# Force Fastener Rate Book

The Force Fastener price book as an Android app: every screw size and list price (Regular and
Bill), customers with their discount or margin and special rates, and price lists to send as a
PDF, a picture or a WhatsApp message, in English or Gujarati.

**Install:** on the phone, open this repository's Releases page, tap **ForceFastener-test.apk**
under "test-build", and open the download. Newer builds install over older ones.

**Moving from the old app:** in the old app tap Settings → Save backup; in this app tap
Settings → Restore from backup and pick that file. Customers, discounts and special rates come
across, and drywall and chipboard take the 1 December 2026 prices.

How a rate is worked out is in `lib/logic/rates.dart`; development notes are in CLAUDE.md.
