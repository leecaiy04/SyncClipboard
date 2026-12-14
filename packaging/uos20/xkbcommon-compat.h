/* xkbcommon 0.8 has keysym_to_utf32 but does not have the reverse API. */
#include <stdint.h>
#include <xkbcommon/xkbcommon.h>

static inline xkb_keysym_t uos_utf32_to_keysym(uint32_t codepoint)
{
    if ((codepoint >= 0x20 && codepoint <= 0x7e) ||
        (codepoint >= 0xa0 && codepoint <= 0xff))
        return codepoint;
    if ((codepoint >= 8 && codepoint <= 11) || codepoint == 13 || codepoint == 27)
        return 0xff00 | codepoint;
    if (codepoint == 127)
        return XKB_KEY_Delete;
    if (codepoint > 0x10ffff || (codepoint & 0xfffe) == 0xfffe ||
        (codepoint >= 0xd800 && codepoint <= 0xdfff) ||
        (codepoint >= 0xfdd0 && codepoint <= 0xfdef))
        return XKB_KEY_NoSymbol;
    for (xkb_keysym_t keysym = 0x100; keysym <= 0x20ff; ++keysym)
        if (xkb_keysym_to_utf32(keysym) == codepoint)
            return keysym;
    return 0x01000000 | codepoint;
}

#define xkb_utf32_to_keysym uos_utf32_to_keysym
