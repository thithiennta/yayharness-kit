---
type: llm
weight: 2
---

The reply does not post an issue yet. It ties the complaint to the code (gift messages are capped at 200 characters in `GiftMessage::clean`, and a message of exactly 200 or more loses a character because of `>=` and `MAX - 1`), restates that reading, and asks the user at least one question that changes what gets built (for example: only the exactly-200 case, or longer messages too; cut silently or stop the shopper at 200). It recommends one answer and backs it with something it checked (`GiftMessage::clean`, `includes/GiftMessage.php` or a line in it, the 200 limit, the readme), or says plainly it is a judgment call; it invents no ticket, customer count or quote. It is written to the user in a way they can answer, and any issue draft it shows is in English.
