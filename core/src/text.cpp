#include <algorithm>
#include <utility>
#include "ks1/simulation.hpp"
namespace ks1 {
std::string lower_ascii(const std::string& s) {
    std::string o = s;
    for (auto& c : o) if (c >= 'A' && c <= 'Z') c += 32;
    return o;
}
static bool wordy(unsigned char c) { return c >= 0x80 || (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z'); }
// Whole-word match for Latin text; substring match for Devanagari.
bool has_word(const std::string& h, const std::string& n) {
    if (n.empty()) return false;
    bool latin = static_cast<unsigned char>(n[0]) < 0x80;
    for (size_t p = h.find(n); p != std::string::npos; p = h.find(n, p + 1)) {
        if (!latin) return true;
        bool l = p == 0 || !wordy(h[p - 1]), r = p + n.size() >= h.size() || !wordy(h[p + n.size()]);
        if (l && r) return true;
    }
    return false;
}
using List = std::vector<const char*>;
static bool any(const std::string& t, const List& l) {
    return std::any_of(l.begin(), l.end(), [&](const char* w) { return has_word(t, w); });
}
Reading read_text(const std::string& text, const json& careers) {
    static const std::vector<std::pair<const char*, List>> I = {
        {"insult", {"idiot", "stupid", "shut up", "bewakoof", "bewkoof", "gadha", "pagal", "hate you", "useless", "chup", "बेवकूफ", "गधा", "पागल", "चुप"}},
        {"sorry", {"sorry", "maaf", "maafi", "apologise", "apologize", "माफ", "सॉरी"}},
        {"contact", {"number", "phone number", "contact", "whatsapp", "नंबर", "फोन"}},
        {"invite", {"chaloge", "chalogi", "chalein", "chalo", "milte", "miloge", "milogi", "meet", "hang out", "join me", "coffee", "chai peene", "come with me", "चलोगे", "चलोगी", "चलें", "मिलते", "मिलोगे", "चाय पीने"}},
        {"help", {"help", "madad", "refer", "referral", "introduce", "milwa", "milwao", "मदद", "मिलवा", "सहायता"}},
        {"job", {"job", "naukri", "vacancy", "hiring", "career", "interview", "kaam dhund", "kaam chahiye", "looking for work", "नौकरी", "काम चाहिए", "इंटरव्यू"}},
        {"occupation", {"what do you do", "kya karte", "kya karti", "your work", "your job", "aapka kaam", "क्या करते", "क्या करती", "आपका काम"}},
        {"how", {"how are you", "how are u", "how r u", "kaise ho", "kaisi ho", "kaise hain", "kaisi hain", "kya haal", "how is it going", "whats up", "what's up", "कैसे", "कैसी", "क्या हाल"}},
        {"name", {"your name", "who are you", "naam kya", "aapka naam", "tumhara naam", "kaun ho", "आपका नाम", "नाम क्या", "कौन"}},
        {"interests", {"hobby", "hobbies", "free time", "shauk", "pasand", "you like", "interests", "शौक", "पसंद"}},
        {"goal", {"dream", "goal", "future", "sapna", "sapne", "aage kya", "सपना", "सपने"}},
        {"city", {"kanpur", "moti jheel", "temple", "mandir", "metro", "city", "sheher", "shehar", "where is", "kahan hai", "कानपुर", "मोती झील", "मंदिर", "शहर", "कहाँ"}},
        {"remember", {"remember me", "yaad hai", "yaad ho", "yaad hoon", "pehchana", "याद", "पहचाना"}},
        {"praise", {"great", "awesome", "nice", "beautiful", "badhiya", "accha laga", "achha laga", "mast", "zabardast", "good to meet", "बढ़िया", "अच्छा लगा", "शानदार"}},
        {"thanks", {"thanks", "thank you", "dhanyavad", "shukriya", "धन्यवाद", "शुक्रिया"}},
        {"bye", {"bye", "goodbye", "alvida", "see you", "phir milte", "phir milenge", "chalta hoon", "chalti hoon", "फिर मिल", "अलविदा"}},
        {"greeting", {"hello", "hi", "hey", "namaste", "namaskar", "good morning", "good evening", "ram ram", "salaam", "नमस्ते", "नमस्कार", "हैलो", "राम राम"}}};
    static const List hing = {"hai", "hoon", "hun", "kya", "kaise", "kaisi", "mujhe", "main", "mera", "meri", "aap", "tum", "nahi", "naukri", "chahiye", "ho", "ka", "ki", "ke", "bhai", "yaar", "karo", "karte", "karti", "haal", "namaste", "chaloge", "chalogi", "madad", "acha", "accha", "haan", "kar", "raha", "rahi", "se", "mein"};
    Reading r;
    std::string t = lower_ascii(text);
    r.lang = "en";
    if (t.find("\xE0\xA4") != std::string::npos || t.find("\xE0\xA5") != std::string::npos) r.lang = "hi";
    else if (any(t, hing)) r.lang = "hinglish";
    for (auto& [name, words] : I) if (any(t, words)) r.intents.push_back(name);
    auto has = [&](const char* n) { return std::find(r.intents.begin(), r.intents.end(), n) != r.intents.end(); };
    if (has("insult")) r.tone = -1;
    else {
        if (has("greeting") || has("how")) r.tone += 0.25;
        if (has("thanks") || has("praise")) r.tone += 0.5;
        if (has("sorry")) r.tone += 0.4;
        r.tone = std::min(1.0, r.tone);
    }
    for (auto& c : careers)
        for (auto& k : c["topics"]) if (r.topic.empty() && has_word(t, k)) r.topic = c["id"];
    return r;
}
}  // namespace ks1
