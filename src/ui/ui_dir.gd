class_name UIDir
extends RefCounted
## Reading direction, money and numbers. Every screen asks this file instead of
## hard-coding left and right, so the Arabic pass is a data change, not a rewrite.

const RTL_LANGUAGES: Array[String] = ["ar", "fa", "he", "ur", "ps", "sd"]
## Egyptian Arabic for the pound, as data/content-notes.md asks the layout to render it.
const ARABIC_CURRENCY := "ج.م"

static var language: String = "en"
static var force_rtl: bool = false


static func set_language(code: String) -> void:
    language = code.strip_edges().to_lower()


static func is_rtl() -> bool:
    if force_rtl:
        return true
    return RTL_LANGUAGES.has(language.substr(0, 2))


static func layout() -> int:
    return Control.LAYOUT_DIRECTION_RTL if is_rtl() else Control.LAYOUT_DIRECTION_LTR


## Where a line starts: left in English, right in Arabic.
static func align_start() -> int:
    return HORIZONTAL_ALIGNMENT_RIGHT if is_rtl() else HORIZONTAL_ALIGNMENT_LEFT


static func align_end() -> int:
    return HORIZONTAL_ALIGNMENT_LEFT if is_rtl() else HORIZONTAL_ALIGNMENT_RIGHT


static func text_direction() -> Control.TextDirection:
    return Control.TEXT_DIRECTION_RTL if is_rtl() else Control.TEXT_DIRECTION_AUTO


## Digits stay in the order a player reads numbers, whatever the paragraph does.
static func number(value: int) -> String:
    var digits := str(absi(value))
    var out := ""
    var count := 0
    for index in range(digits.length() - 1, -1, -1):
        out = digits[index] + out
        count += 1
        if count % 3 == 0 and index > 0:
            out = "," + out
    return ("-" if value < 0 else "") + out


## Wrap a run in a left-to-right isolate so bidi cannot reorder it.
static func isolate(text: String) -> String:
    return "\u2066" + text + "\u2069"


## "E£ 2,940" in English, "2,940 E£" in Arabic, with the digits isolated either way.
static func money(currency: String, amount: int) -> String:
    var figures := number(amount)
    if is_rtl():
        return "%s %s" % [isolate(figures), currency]
    return "%s %s" % [currency, figures]


## Same, but for an amount that already carries its own sign ("+80").
static func signed_money(currency: String, amount: int) -> String:
    var figures := ("+" if amount > 0 else "") + number(amount)
    if is_rtl():
        return "%s %s" % [isolate(figures), currency]
    return "%s %s" % [currency, figures]


static func apply(control: Control) -> void:
    control.layout_direction = layout()
